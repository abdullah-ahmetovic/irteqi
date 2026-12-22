import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../utils/config.dart';

/// Greška sa API-ja sa porukom za korisnika.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.field});

  final String message;
  final int? statusCode;

  /// Polje na koje se greška odnosi (npr. „username“), ako ga je API naveo.
  final String? field;

  @override
  String toString() => message;
}

/// Tekst greške za korisnika. Ostale greške (disk, štampač, zvuk) imaju tehnički opis, pa on ide samo u konzolu.
String errorText(Object error) {
  if (error is String) return error;
  if (error is ApiException) return error.message;
  debugPrint('Neočekivana greška: $error');
  return 'Došlo je do neočekivane greške. Pokušajte ponovo.';
}

/// Fajl za slanje (slika profila ili obavijesti).
class UploadFile {
  UploadFile({required this.field, required this.name, required this.bytes, required this.mimeType});

  final String field, name, mimeType;
  final Uint8List bytes;
}

/// Jedino mjesto koje šalje HTTP zahtjeve: dodaje JWT token, čita greške API-ja
/// i javlja kad je prijava istekla (401).
class ApiClient {
  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  static const _timeout = Duration(seconds: 30);

  final http.Client _client;
  String? token;

  /// Poziva se kad API odbije token (istekla prijava ili blokiran korisnik).
  void Function()? onUnauthorized;

  Map<String, String> get authHeaders => {if (token != null) 'Authorization': 'Bearer $token'};

  Uri uri(String path, [Map<String, dynamic>? query]) {
    final parameters = <String, String>{};
    query?.forEach((key, value) {
      if (value != null && value.toString().isNotEmpty) parameters[key] = value.toString();
    });
    final url = Uri.parse('${Config.apiBaseUrl}/$path');
    return parameters.isEmpty ? url : url.replace(queryParameters: parameters);
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) => _sendJson('GET', path, query: query);

  Future<dynamic> post(String path, [Object? body]) => _sendJson('POST', path, body: body);

  Future<dynamic> put(String path, {Object? body, Map<String, dynamic>? query}) =>
      _sendJson('PUT', path, body: body, query: query);

  Future<dynamic> delete(String path) => _sendJson('DELETE', path);

  /// Preuzimanje fajla (snimak, PDF).
  Future<Uint8List> getBytes(String path, {Map<String, dynamic>? query}) async {
    final response = await _send(http.Request('GET', uri(path, query)));
    return response.bodyBytes;
  }

  /// Slanje forme sa fajlom (multipart/form-data).
  Future<dynamic> sendForm(String method, String path, Map<String, String> fields, UploadFile? file) async {
    final request = http.MultipartRequest(method, uri(path))..fields.addAll(fields);
    if (file != null) {
      request.files.add(http.MultipartFile.fromBytes(
        file.field,
        file.bytes,
        filename: file.name,
        contentType: MediaType.parse(file.mimeType),
      ));
    }
    return _decode(await _send(request));
  }

  Future<dynamic> _sendJson(String method, String path, {Object? body, Map<String, dynamic>? query}) async {
    final request = http.Request(method, uri(path, query));
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }
    return _decode(await _send(request));
  }

  Future<http.Response> _send(http.BaseRequest request) async {
    request.headers.addAll(authHeaders);
    final http.Response response;
    try {
      response = await http.Response.fromStream(await _client.send(request).timeout(_timeout)).timeout(_timeout);
    } on TimeoutException {
      throw ApiException('Server ne odgovara. Pokušajte ponovo.');
    } on SocketException {
      throw ApiException('Server nije dostupan. Provjerite da li je API pokrenut.');
    } on http.ClientException {
      throw ApiException('Server nije dostupan. Provjerite da li je API pokrenut.');
    }

    if (response.statusCode >= 200 && response.statusCode < 300) return response;
    if (response.statusCode == 401 && token != null) onUnauthorized?.call();
    throw _apiError(response);
  }

  dynamic _decode(http.Response response) =>
      response.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(response.bodyBytes));

  /// API vraća { "errors": { "polje": ["poruka"] } } — sve poruke se spajaju u jedan tekst.
  ApiException _apiError(http.Response response) {
    try {
      final errors = (_decode(response) as Map<String, dynamic>)['errors'] as Map<String, dynamic>;
      final messages = errors.values.expand((e) => List<String>.from(e as List)).toSet();
      if (messages.isNotEmpty) {
        return ApiException(messages.join('\n'), statusCode: response.statusCode, field: errors.length == 1 ? _fieldName(errors.keys.first) : null);
      }
    } catch (_) {
      // Odgovor bez tijela ili bez poznatog formata — koristi se opšta poruka ispod.
    }
    final message = switch (response.statusCode) {
      401 => 'Prijava je istekla. Prijavite se ponovo.',
      403 => 'Nemate pravo na ovu radnju.',
      404 => 'Traženi zapis ne postoji.',
      413 => 'Fajl je prevelik.',
      _ => 'Došlo je do greške (${response.statusCode}). Pokušajte ponovo.',
    };
    return ApiException(message, statusCode: response.statusCode);
  }

  /// „Email“ (provjera modela na API-ju) i „email“ (poslovno pravilo) su isto polje.
  static String _fieldName(String key) => key.isEmpty ? key : key[0].toLowerCase() + key.substring(1);
}
