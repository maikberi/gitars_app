import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/song.dart';

class LicensedSongApiException implements Exception {
  const LicensedSongApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Client for an owned or licensed song catalog. This is not a URL proxy.
/// The server looks up its own authorized records by catalog identifier.
class LicensedSongApiClient {
  LicensedSongApiClient(this.client, this.endpoint);

  final http.Client client;
  final Uri endpoint;

  static Uri? get configuredEndpoint {
    const value = String.fromEnvironment('LICENSED_SONG_API_URL');
    if (value.trim().isEmpty) return null;
    // An explicitly misconfigured endpoint is an error, not a fallback.
    return Uri.tryParse(value) ?? Uri();
  }

  Future<SongDetails> fetch(SongSummary song) async {
    if (endpoint.scheme != 'https' ||
        endpoint.host.isEmpty ||
        endpoint.userInfo.isNotEmpty ||
        endpoint.hasFragment) {
      throw const LicensedSongApiException('Неверный адрес каталога песен');
    }
    final uri = endpoint.replace(queryParameters: {
      ...endpoint.queryParameters,
      'id': song.id,
    });
    final http.Response response;
    try {
      response = await client.get(uri, headers: {
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const LicensedSongApiException('Каталог не ответил вовремя');
    } catch (_) {
      throw const LicensedSongApiException('Нет соединения с каталогом песен');
    }

    if (response.statusCode == 404) {
      throw const LicensedSongApiException('Песня отсутствует в каталоге');
    }
    if (response.statusCode != 200) {
      throw LicensedSongApiException('Ошибка каталога: HTTP ${response.statusCode}');
    }

    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map || data['id'] != song.id || data['lines'] is! List) {
        throw const FormatException('Invalid song response');
      }
      final lines = <SongLine>[];
      for (final row in data['lines'] as List) {
        if (row is! Map || row['text'] is! String || row['chord'] is! bool) {
          throw const FormatException('Invalid song row');
        }
        lines.add(SongLine(text: row['text'] as String, isChordLine: row['chord'] as bool));
      }
      final result = SongDetails(summary: song, lines: lines);
      if (result.contentQuality == 0) {
        throw const LicensedSongApiException('В каталоге нет текста или аккордов');
      }
      return result;
    } on LicensedSongApiException {
      rethrow;
    } catch (_) {
      throw const LicensedSongApiException('Каталог вернул неверный формат песни');
    }
  }
}
