import 'dart:convert';

import 'package:dietograms/output_delivery.dart';

import 'package:dietograms/generation_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'authenticated start and cancel use the same endpoint contract',
    () async {
      final requests = <http.Request>[];
      final api = GenerationApi(
        Uri.https('api.example.test', '/jobs'),
        () async => 'test-token',
        client: MockClient((request) async {
          requests.add(request);
          return http.Response('{"jobId":"JOB-42"}', 202);
        }),
      );
      addTearDown(api.close);
      expect(
        await api.start(
          requestId: 'REQUEST-1',
          clientId: 'DIA-1001',
          workspaceId: 'OWNER-1',
          input: {'review': true},
        ),
        'JOB-42',
      );
      await api.cancel('JOB-42', workspaceId: 'OWNER-1');
      expect(requests.first.headers['authorization'], 'Bearer test-token');
      expect(requests.first.followRedirects, isFalse);
      expect(jsonDecode(requests.first.body), {
        'requestId': 'REQUEST-1',
        'clientId': 'DIA-1001',
        'workspaceId': 'OWNER-1',
        'input': {'review': true},
        'output': outputDelivery(),
      });
      expect(requests.last.url.path, '/jobs/JOB-42/cancel');
    },
  );

  test('invalid endpoints and missing tokens cannot send requests', () async {
    expect(GenerationApi.parseEndpoint('http://api.example.test/jobs'), isNull);
    expect(
      GenerationApi.parseEndpoint('https://api.example.test/jobs?key=x'),
      isNull,
    );
    for (final endpoint in [
      'https://api.example.test',
      'https://api.example.test/jobs/',
      'https://api.example.test/jobs%2F',
      'https://user:password@api.example.test/jobs',
      'https://api.example.test/jobs?',
      'https://api.example.test/jobs#',
      ' https://api.example.test/jobs',
      'https://api.example.test/jobs ',
    ]) {
      expect(GenerationApi.parseEndpoint(endpoint), isNull, reason: endpoint);
    }
    final api = GenerationApi(
      Uri.https('api.example.test', '/jobs'),
      () async => null,
      client: MockClient(
        (request) async => throw StateError('Unexpected request'),
      ),
    );
    addTearDown(api.close);
    await expectLater(
      api.cancel('JOB-42', workspaceId: 'OWNER-1'),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('Sign in'),
        ),
      ),
    );
    await expectLater(
      api.cancel('../other', workspaceId: 'OWNER-1'),
      throwsStateError,
    );
  });
}
