import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:html/parser.dart' as html;
import 'package:htt' 'p/http.dart' as http;

import '../lib/data/services/amdm_parser.dart';
import 'licensed_catalog.dart';

class SongApi {
  SongApi(this.client, {required this.allowedOrigin, this.licensedCatalog});

  final LicensedCatalog? licensedCatalog;

  final http.Client client;
  final String allowedOrigin;
  final _cache = <String, ({DateTime expiresAt, String body})>{};
  final _loading = <String, Future<String?>>{};

  static final _songPath =
      RegExp(r'^/akkordi/[a-zA-Z0-9_-]+/[0-9]+/[a-zA-Z0-9_-]+/?$');

  Future<void> handle(HttpRequest request) async {
    final response = request.response;
    response.headers
        .set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8');
    final origin = request.headers.value('origin');
    if (origin != null && origin != allowedOrigin) {
      response.statusCode = HttpStatus.forbidden;
      await response.close();
      return;
    }
    if (origin != null) {
      response.headers.set('access-control-allow-origin', origin);
      response.headers.set('vary', 'Origin');
    }
    try {
      if (request.method != 'GET') {
        response.statusCode = HttpStatus.methodNotAllowed;
      } else if (request.uri.path == '/health') {
        response.write('{"ok":true}');
      } else if (request.uri.path.startsWith('/licensed/')) {
        final catalog = licensedCatalog;
        if (catalog == null) {
          response.statusCode = HttpStatus.serviceUnavailable;
          response.write('{"error":"licensed_catalog_not_configured"}');
        } else {
          catalog.handle(request);
        }
      } else if (request.uri.path == '/song') {
        final requested = request.uri.queryParameters['path'];
        if (requested == null || !_songPath.hasMatch(requested)) {
          response.statusCode = HttpStatus.badRequest;
          return;
        }
        final path = requested.endsWith('/') ? requested : '$requested/';
        final cached = _cache[path];
        String? body;
        if (cached != null && cached.expiresAt.isAfter(DateTime.now())) {
          body = cached.body;
        } else {
          if (!_loading.containsKey(path) && _loading.length >= 16) {
            response.statusCode = HttpStatus.serviceUnavailable;
            return;
          }
          body = await _loading.putIfAbsent(
            path,
            () => _load(path).whenComplete(() {
              _loading.remove(path);
            }),
          );
        }
        if (body == null) {
          response.statusCode = HttpStatus.notFound;
        } else {
          response.headers
              .set(HttpHeaders.cacheControlHeader, 'public, max-age=300');
          response.write(body);
        }
      } else {
        response.statusCode = HttpStatus.notFound;
      }
    } on TimeoutException {
      response.statusCode = HttpStatus.gatewayTimeout;
    } catch (_) {
      response.statusCode = HttpStatus.badGateway;
    } finally {
      await response.close();
    }
  }

  Future<String?> _load(String path) async {
    final body = await _fetch(path).timeout(const Duration(seconds: 8));
    if (body == null) return null;
    if (_cache.length >= 512) _cache.remove(_cache.keys.first);
    _cache[path] =
        (expiresAt: DateTime.now().add(const Duration(hours: 2)), body: body);
    return body;
  }

  Future<String?> _fetch(String path) async {
    final request = http.Request('GET', Uri.https('amdm.ru', path))
      ..followRedirects = false;
    final response = await client.send(request);
    if (response.statusCode != HttpStatus.ok) {
      await response.stream.drain<void>();
      if (response.statusCode == HttpStatus.notFound) return null;
      throw HttpException('AmDm returned ${response.statusCode}');
    }
    final bytes = <int>[];
    await for (final chunk in response.stream) {
      bytes.addAll(chunk);
      if (bytes.length > 2 * 1024 * 1024)
        throw const FormatException('Song page exceeds size limit');
    }
    final lines = AmdmParser.parseSongLines(html.parse(bytes));
    if (lines == null ||
        !lines
            .any((line) => !line.isChordLine && line.text.trim().isNotEmpty) ||
        !lines.any((line) => line.isChordLine)) return null;
    return jsonEncode({
      'lines': [
        for (final line in lines)
          {'text': line.text, 'chord': line.isChordLine},
      ],
    });
  }
}

Future<void> main() async {
  final port = int.parse(Platform.environment['PORT'] ?? '8080');
  final client = http.Client();
  final api = SongApi(
    client,
    licensedCatalog: await LicensedCatalog.fromEnvironment(),
    allowedOrigin:
        Platform.environment['WEB_ORIGIN'] ?? 'https://maikberi.github.io',
  );
  final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
  stdout.writeln('Song API listening on port $port');
  await for (final request in server) {
    unawaited(api.handle(request));
  }
}
