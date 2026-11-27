import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kuarpass/src/qr/qr_session_api.dart';
import 'package:kuarpass/src/qr/qr_session_link.dart';

void main() {
  final browserKey = base64Url
      .encode([4, ...List<int>.filled(64, 1)])
      .replaceAll('=', '');
  final sessionId = List.filled(32, 'a').join();
  final qr = 'https://qrpass.tech/r/$sessionId#k=$browserKey';

  test('accepts the proposed QR format and rejects untrusted origins', () {
    final link = QrSessionLink.parse(qr);
    expect(link.sessionId, sessionId);
    expect(link.browserPublicKey, browserKey);
    expect(
      () => QrSessionLink.parse(qr.replaceFirst('qrpass.tech', 'evil.test')),
      throwsFormatException,
    );
    expect(
      () => QrSessionLink.parse(qr.replaceFirst('#k=', '#x=')),
      throwsFormatException,
    );
    expect(
      () => QrSessionLink.parse(qr.replaceFirst('https:', 'http:')),
      throwsFormatException,
    );
  });

  test('creates a session using the Swagger path', () async {
    final api = QrSessionApi(
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.toString(), 'https://qrpass.tech/v1/api/session');
        return http.Response(
          jsonEncode({
            'session_id': 'session-1',
            'link': 'https://qrpass.tech/r/session-1',
            'expires_in': 60,
          }),
          200,
        );
      }),
    );
    final result = await api.createSession();
    expect(result.sessionId, 'session-1');
    expect(result.expiresIn, 60);
  });

  test('session IDs must be exactly 32 lowercase hex characters', () {
    for (final invalid in ['a' * 31, 'a' * 33, 'A' * 32, 's' * 32]) {
      expect(
        () =>
            QrSessionLink.parse('https://qrpass.tech/r/$invalid#k=$browserKey'),
        throwsFormatException,
      );
    }
    expect(() => QrSessionLink.parse('$qr='), throwsFormatException);
  });

  test('POST sends only a Swagger-shaped encrypted list', () async {
    final api = QrSessionApi(
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/v1/api/credentials');
        expect(request.url.queryParameters['session'], 'session-1');
        expect(request.headers['content-type'], 'application/json');
        expect(jsonDecode(request.body), [
          {
            'version': '1',
            'phone_pub': 'public',
            'nonce': 'nonce',
            'ciphertext': 'encrypted',
          },
        ]);
        return http.Response('{"success":true,"message":"ok"}', 200);
      }),
    );
    final result = await api.postCredentials(
      sessionId: 'session-1',
      credentials: const [
        EncryptedCredential(
          version: '1',
          phonePublicKey: 'public',
          nonce: 'nonce',
          ciphertext: 'encrypted',
        ),
      ],
    );
    expect(result.success, isTrue);
  });

  test('GET parses encrypted data without interpreting plaintext', () async {
    final api = QrSessionApi(
      client: MockClient((request) async {
        expect(request.url.path, '/v1/api/credentials');
        expect(request.url.queryParameters['session'], 'session-1');
        return http.Response(
          jsonEncode({
            'count': 1,
            'expires_in': 30,
            'credentials': [
              {
                'version': '1',
                'phone_pub': 'public',
                'nonce': 'nonce',
                'ciphertext': 'encrypted',
              },
            ],
          }),
          200,
        );
      }),
    );
    final result = await api.getCredentials('session-1');
    expect(result.count, 1);
    expect(result.credentials.single.ciphertext, 'encrypted');
  });

  test('HTTP errors do not expose response contents', () async {
    final api = QrSessionApi(
      client: MockClient((_) async => http.Response('secret', 404)),
    );
    try {
      await api.getCredentials('expired');
      fail('Expected QR API error');
    } on QrApiException catch (error) {
      expect(error.statusCode, 404);
      expect(error.toString(), isNot(contains('secret')));
    }
  });
}
