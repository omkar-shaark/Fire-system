import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'models.dart';

/// A failure with a message fit to show to the user.
class ApiException implements Exception {
  const ApiException(this.message, {this.signedOut = false});

  final String message;

  /// The server refused the session, rather than being unreachable.
  final bool signedOut;

  @override
  String toString() => message;
}

/// Everything the app needs from the server. See API_FOR_BACKEND.md.
abstract interface class PanelApi {
  /// Returns the access token.
  Future<String> signIn(String userId, String password);

  Future<Panel> panel(String token);

  Future<void> signOut(String token);
}

/// The only file that knows the server's addresses and field names, together
/// with models.dart. Adjust these two if the backend differs.
class HttpPanelApi implements PanelApi {
  HttpPanelApi(this.baseUrl, {http.Client? client}) : _client = client ?? http.Client();

  final String baseUrl;

  /// One client, so that the connection stays open between updates.
  final http.Client _client;

  static const _timeout = Duration(seconds: 8);
  static const _unreachable = 'Cannot reach the server. Check your internet connection.';
  static const _unexpected = 'The server sent an unexpected answer. Please try again.';

  @override
  Future<String> signIn(String userId, String password) async {
    final response = await _send(
      (client) => client.post(
        _uri('auth/login'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'userId': userId, 'password': password}),
      ),
    );
    if (response.statusCode == 400 || response.statusCode == 401) {
      throw const ApiException('The user ID or password is incorrect.');
    }
    if (response.statusCode == 429) {
      throw const ApiException('Too many attempts. Wait a few minutes, then try again.');
    }
    final token = _body(response)['accessToken'];
    if (token is! String || token.isEmpty) throw const ApiException(_unexpected);
    return token;
  }

  @override
  Future<Panel> panel(String token) async {
    final response = await _send((client) => client.get(_uri('panel'), headers: _bearer(token)));
    if (response.statusCode == 401) {
      throw const ApiException('Your session has ended. Sign in again.', signedOut: true);
    }
    try {
      return Panel.fromJson(_body(response));
    } on FormatException {
      throw const ApiException(_unexpected);
    }
  }

  @override
  Future<void> signOut(String token) =>
      _send((client) => client.post(_uri('auth/logout'), headers: _bearer(token)));

  Map<String, String> _bearer(String token) => {'Authorization': 'Bearer $token'};

  Uri _uri(String path) {
    final base = Uri.tryParse(baseUrl);
    if (base == null || !base.hasAuthority) {
      throw const ApiException('This app has no server address yet. Contact SAARK.');
    }
    if (kReleaseMode && base.scheme != 'https') {
      throw const ApiException('This app needs a secure (https) server address. Contact SAARK.');
    }
    return base.resolve('/api/v1/$path');
  }

  Future<http.Response> _send(Future<http.Response> Function(http.Client) request) async {
    try {
      return await request(_client).timeout(_timeout);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('The server took too long to answer.');
    } on Exception {
      throw const ApiException(_unreachable);
    }
  }

  Json _body(http.Response response) {
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw ApiException('The server had a problem (${response.statusCode}). Please try again.');
    }
    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is Json) return body;
    } on FormatException {
      // Falls through to the same message.
    }
    throw const ApiException(_unexpected);
  }
}
