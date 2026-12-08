import 'output_delivery.dart';

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

typedef TokenProvider = Future<String?> Function();

class GenerationApi {
  GenerationApi(this.endpoint, this.token, {http.Client? client})
    : _client = client ?? http.Client();

  final Uri endpoint;
  final TokenProvider token;
  final http.Client _client;

  static const configuredEndpoint = String.fromEnvironment(
    'DIA_GENERATION_ENDPOINT',
  );

  static Uri? parseEndpoint(String value) {
    final uri = Uri.tryParse(value);
    if (value != value.trim() ||
        uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.path.isEmpty ||
        Uri.decodeComponent(uri.path).endsWith('/')) {
      return null;
    }
    return uri;
  }

  Future<String> start({
    required String requestId,
    required String clientId,
    required String workspaceId,
    required Map<String, dynamic> input,
    String? templateId,
  }) async {
    final response = await _post(endpoint, {
      'requestId': requestId,
      'clientId': clientId,
      'workspaceId': workspaceId,
      'input': input,
      'output': templateId == null
          ? outputDelivery()
          : outputDelivery(templateId: templateId),
    });
    final Object? body;
    try {
      body = jsonDecode(response.body);
    } on FormatException {
      throw StateError('The generation service returned an invalid response.');
    }
    final jobId = body is Map ? body['jobId'] : null;
    if (jobId is! String || !_safeId.hasMatch(jobId)) {
      throw StateError('The generation service returned an invalid job ID.');
    }
    return jobId;
  }

  static final _safeId = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

  Future<void> cancel(String jobId, {required String workspaceId}) async {
    if (!_safeId.hasMatch(jobId)) throw StateError('Invalid generation job.');
    await _post(endpoint.replace(path: '${endpoint.path}/$jobId/cancel'), {
      'workspaceId': workspaceId,
    });
  }

  Future<http.Response> _post(Uri url, Map<String, dynamic> payload) async {
    final bearer = await token().timeout(const Duration(seconds: 15));
    if (bearer == null || bearer.isEmpty) {
      throw StateError('Sign in again before using generation.');
    }
    final request = http.Request('POST', url)
      ..followRedirects = false
      ..headers.addAll({
        'Authorization': 'Bearer $bearer',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      })
      ..body = jsonEncode(payload);
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 30));
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response;
    }
    throw StateError(switch (response.statusCode) {
      401 || 403 => 'This account cannot use generation.',
      402 => 'Your workspace does not have enough credits.',
      409 => 'A generation is already in progress or this request conflicts with an earlier one.',
      422 => 'The generation service could not accept these answers.',
      429 => 'Too many generation requests. Try again later.',
      _ => 'The generation service is temporarily unavailable.',
    });
  }

  void close() => _client.close();
}
