import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;

import '../models/artist.dart';
import '../models/song.dart';
import 'amdm_parser.dart';

/// Бросается, когда источник данных недоступен или прислал неожиданный ответ.
class ChordsApiException implements Exception {
  ChordsApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Слой доступа к данным о песнях/аккордах.
///
/// Публичного API для русскоязычных аккордов не существует, поэтому данные
/// берутся с открытых страниц источника и превращаются в типизированные
/// модели через [AmdmParser]. Здесь — только сетевая часть: получить HTML.
class ChordsApiService {
  ChordsApiService({http.Client? client, this.useProxies = kIsWeb})
      : _client = client ?? http.Client();

  final bool useProxies;
  final http.Client _client;
  static const _baseUrl = AmdmParser.baseUrl;
  static const _nativeTimeout = Duration(seconds: 12);
  static const _proxyTimeout = Duration(seconds: 9);

  /// В браузере (Flutter Web) прямой запрос к amdm.ru с чужого домена
  /// блокируется политикой CORS — amdm.ru не присылает заголовок
  /// `Access-Control-Allow-Origin`. На Android/iOS/desktop этого
  /// ограничения нет, там ходим напрямую; в вебе запускаем несколько
  /// публичных CORS-прокси ОДНОВРЕМЕННО и берём тот, что ответит первым —
  /// бесплатные сервисы такого рода сами по себе нестабильны, а гонка
  /// вместо очереди по одному не даёт ждать по 30+ секунд, пока
  /// перебираются все варианты один за другим.
  static const List<String Function(String)> _corsProxies = [
    _viaAllOrigins,
    _viaCorsProxyIo,
    _viaCodeTabs,
    _viaThingproxy,
  ];

  static String _viaAllOrigins(String url) =>
      'https://api.allorigins.win/raw?url=${Uri.encodeComponent(url)}';

  static String _viaCorsProxyIo(String url) =>
      'https://corsproxy.io/?url=${Uri.encodeComponent(url)}';

  static String _viaCodeTabs(String url) =>
      'https://api.codetabs.com/v1/proxy?quest=${Uri.encodeComponent(url)}';

  static String _viaThingproxy(String url) =>
      'https://thingproxy.freeboard.io/fetch/$url';

  Future<Document> _getDocument(Uri uri) async {
    if (!useProxies) {
      final response = await _requestOrThrow(uri, _nativeTimeout);
      return html_parser.parse(response.body);
    }
    return _raceProxies(uri);
  }

  /// Стучится сразу во все прокси и возвращает результат первого, кто
  /// ответил успешно; падает только если провалились все.
  Future<Document> _raceProxies(Uri uri, {bool song = false}) {
    final completer = Completer<Document>();
    var remaining = _corsProxies.length;
    Object lastError = ChordsApiException('Не удалось подключиться к серверу');

    for (final proxy in _corsProxies) {
      final proxied = Uri.parse(proxy(uri.toString()));
      _requestOrThrow(proxied, _proxyTimeout).then((response) {
        if (completer.isCompleted) return;
        final doc = html_parser.parse(response.body);
        if (song && AmdmParser.parseSongLines(doc) == null) {
          throw ChordsApiException('Источник не вернул текст песни');
        }
        completer.complete(doc);
      }).catchError((Object e) {
        lastError = e;
        remaining--;
        if (remaining == 0 && !completer.isCompleted) {
          completer.completeError(lastError);
        }
      });
    }

    return completer.future;
  }

  Future<http.Response> _requestOrThrow(Uri uri, Duration timeout) async {
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(timeout);
    } catch (_) {
      throw ChordsApiException('Не удалось подключиться к серверу');
    }
    if (response.statusCode != 200) {
      throw ChordsApiException('Сервер вернул ошибку ${response.statusCode}');
    }
    return response;
  }

  /// Поиск песен по слову [query]. Пагинация ([page]) на amdm.ru для
  /// результатов поиска не подтверждена, поэтому пока всегда отдаётся
  /// первая страница результатов.
  Future<List<SongSummary>> fetchSongsPage({
    required int page,
    String? query,
  }) async {
    final uri = (query == null || query.isEmpty)
        ? Uri.parse('$_baseUrl/akkordi/popular/')
        : Uri.parse('$_baseUrl/search/?q=${Uri.encodeQueryComponent(query)}');
    final doc = await _getDocument(uri);
    return AmdmParser.parseSongRows(doc);
  }

  /// Список песен по произвольной ссылке исполнителя/подборки/темы —
  /// на amdm.ru все они используют одну и ту же вёрстку списка.
  Future<List<SongSummary>> fetchSongsFromLink(String link) async {
    final uri = Uri.parse(link);
    final doc = await _getDocument(uri);
    final slug = uri.pathSegments.skip(1).firstOrNull;
    if (slug != null) {
      final label =
          doc.querySelector('h1')?.text.trim() ?? slug.replaceAll('_', ' ');
      final items = AmdmParser.artistSongs(doc, slug, label);
      if (items.isNotEmpty) return items;
    }
    return AmdmParser.parseSongRows(doc);
  }

  /// Блок «Популярные исполнители» на главной странице amdm.ru.
  Future<List<Artist>> fetchPopularArtists() async {
    final doc = await _getDocument(Uri.parse(_baseUrl));
    return AmdmParser.parsePopularArtists(doc);
  }

  /// Блок «Аккорды песен по тематике» на главной странице amdm.ru.
  Future<List<SongCollection>> fetchThemeCollections() async {
    final doc = await _getDocument(Uri.parse(_baseUrl));
    return AmdmParser.parseThemeCollections(doc);
  }

  /// Полный текст с аккордами для конкретной песни.
  Future<SongDetails> fetchSongDetails(SongSummary song) async {
    final uri = Uri.parse(song.link);
    final doc = useProxies
        ? await _raceProxies(uri, song: true)
        : await _getDocument(uri);
    final lines = AmdmParser.parseSongLines(doc);
    if (lines == null) {
      throw ChordsApiException('Текст песни не найден');
    }
    return SongDetails(summary: song, lines: lines);
  }

  void dispose() => _client.close();
}
