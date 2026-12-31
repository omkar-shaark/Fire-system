import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../shared/models/json.dart';

/// A failure with a message fit to show to the user.
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;

  /// Null when no answer arrived at all.
  final int? statusCode;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({required http.Client client, required Uri baseUri})
    : _client = client,
      _baseUri = baseUri;

  final http.Client _client;
  final Uri _baseUri;

  /// Called when the server says an open session has ended.
  void Function()? onUnauthorized;

  Uri uri(String path, [Map<String, String?> query = const {}]) {
    final present = {
      for (final entry in query.entries)
        if (entry.value != null) entry.key: entry.value!,
    };
    final resolved = _baseUri.resolve('/api/v1/$path');
    return present.isEmpty ? resolved : resolved.replace(queryParameters: present);
  }

  Future<Json> get(String path, {Map<String, String?> query = const {}}) async {
    try {
      return await _send(() => _client.get(uri(path, query)));
    } on ApiException catch (error) {
      if (error.isUnauthorized) onUnauthorized?.call();
      rethrow;
    }
  }

  Future<Json> post(String path, [Json body = const {}]) => _send(
    () => _client.post(
      uri(path),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    ),
  );

  Future<Json> _send(Future<http.Response> Function() request) async {
    final http.Response response;
    try {
      response = await request().timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const ApiException('The server took too long to answer. Please try again.');
    } on http.ClientException {
      throw const ApiException('Cannot reach the server. Check your internet connection.');
    }
    Object? body;
    try {
      body = response.body.isEmpty ? null : jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      body = null;
    }
    final json = body is Json ? body : null;
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (json == null && response.statusCode != 204) {
        throw const ApiException('The server sent an unexpected answer.');
      }
      return json ?? const {};
    }
    final message = json?['message'];
    throw ApiException(
      message is String && message.isNotEmpty
          ? message
          : 'The server could not complete the request (${response.statusCode}).',
      statusCode: response.statusCode,
    );
  }
}
