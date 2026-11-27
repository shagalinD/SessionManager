import 'dart:async';
import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kuarpass/src/guest/guest_vault_repository.dart';
import 'package:kuarpass/src/qr/qr_session_api.dart';
import 'package:kuarpass/src/qr/qr_session_link.dart';
import 'package:kuarpass/src/qr/qr_transfer_page.dart';
import 'package:kuarpass/src/qr/qr_transfer_service.dart';

import 'fake_guest_vault.dart';

const _id = '0123456789abcdef0123456789abcdef';
// P-256 generator: public key for test-only private scalar d=1.
const _generatorHex =
    '046b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c2964fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5';
final _browser = base64Url
    .encode([
      for (var i = 0; i < _generatorHex.length; i += 2)
        int.parse(_generatorHex.substring(i, i + 2), radix: 16),
    ])
    .replaceAll('=', '');
final _session = QrSessionLink.parse('https://qrpass.tech/r/$_id#k=$_browser');
const _first = GuestCredential(
  id: 'first',
  title: 'Same title',
  url: 'https://example.org',
  login: 'first@example.org',
  password: 'secret-first',
  folder: 'Общее',
);
const _second = GuestCredential(
  id: 'second',
  title: 'Same title',
  url: 'https://example.net',
  login: 'second@example.net',
  password: 'secret-second',
  folder: 'Работа',
);

void main() {
  test(
    'one POST contains only encrypted selected records, with fresh nonces',
    () async {
      var posts = 0;
      final before = DateTime.now().millisecondsSinceEpoch;
      final api = QrSessionApi(
        client: MockClient((request) async {
          posts++;
          expect(request.url.path, '/v1/api/credentials');
          expect(request.url.queryParameters['session'], _id);
          expect(request.headers.containsKey('authorization'), isFalse);
          expect(request.body, isNot(contains('secret-first')));
          expect(request.body, isNot(contains('secret-second')));
          final body = jsonDecode(request.body);
          expect(body, isA<List>());
          if (body is! List) fail('Expected list');
          expect(body.length, 2);
          final nonces = <String>{};
          for (var i = 0; i < body.length; i++) {
            final blob = EncryptedCredential.fromJson(body[i]);
            expect(blob.version, '1');
            expect(blob.phonePublicKey, isNot(contains('=')));
            expect(blob.nonce, isNot(contains('=')));
            expect(blob.ciphertext, isNot(contains('=')));
            expect(_decode(blob.nonce).length, 12);
            nonces.add(blob.nonce);
            final phonePub = _decode(blob.phonePublicKey);
            final key = await Hkdf(hmac: Hmac.sha256(), outputLength: 32)
                .deriveKey(
                  secretKey: SecretKey(phonePub.sublist(1, 33)),
                  nonce: utf8.encode(_id),
                  info: utf8.encode('qrpass-v1$_browser${blob.phonePublicKey}'),
                );
            final combined = _decode(blob.ciphertext);
            final box = SecretBox(
              combined.sublist(0, combined.length - 16),
              nonce: _decode(blob.nonce),
              mac: Mac(combined.sublist(combined.length - 16)),
            );
            final clear = await AesGcm.with256bits().decrypt(
              box,
              secretKey: key,
              aad: utf8.encode('${_id}1'),
            );
            final payload = jsonDecode(utf8.decode(clear));
            expect(payload, isA<Map<String, dynamic>>());
            if (payload is! Map<String, dynamic>) {
              fail('Expected plaintext object');
            }
            expect(payload.keys.toSet(), {'url', 'login', 'password', 'ts'});
            expect(
              payload['password'],
              i == 0 ? 'secret-first' : 'secret-second',
            );
            expect(payload['ts'], greaterThanOrEqualTo(before));
            await expectLater(
              AesGcm.with256bits().decrypt(
                box,
                secretKey: key,
                aad: utf8.encode('wrong-session1'),
              ),
              throwsA(isA<SecretBoxAuthenticationError>()),
            );
          }
          expect(nonces.length, 2);
          return http.Response('{"success":true,"message":"ok"}', 200);
        }),
      );
      await QrTransferService(
        api: api,
      ).send(session: _session, credentials: [_first, _second]);
      expect(posts, 1);
    },
  );

  test('a timed-out POST is not retried', () async {
    var posts = 0;
    final api = QrSessionApi(
      client: MockClient((_) async {
        posts++;
        throw TimeoutException('network');
      }),
    );
    await expectLater(
      QrTransferService(
        api: api,
      ).send(session: _session, credentials: [_first]),
      throwsA(isA<TimeoutException>()),
    );
    expect(posts, 1);
  });

  test('invalid account blocks the entire batch before HTTP', () async {
    var posts = 0;
    final api = QrSessionApi(
      client: MockClient((_) async {
        posts++;
        return http.Response('{}', 200);
      }),
    );
    await expectLater(
      QrTransferService(api: api).send(
        session: _session,
        credentials: [
          _first,
          _second.copyWith(password: ''),
        ],
      ),
      throwsFormatException,
    );
    expect(posts, 0);
  });

  testWidgets('selection by ID, cancel, confirmation and single send', (
    tester,
  ) async {
    var posts = 0;
    final response = Completer<http.Response>();
    final api = QrSessionApi(
      client: MockClient((request) {
        posts++;
        final body = jsonDecode(request.body);
        expect(body, hasLength(1));
        expect(request.body, isNot(contains(_first.password)));
        return response.future;
      }),
    );
    final service = QrTransferService(api: api);
    final repository = FakeGuestVault(
      const GuestVault(
        folders: ['Общее', 'Работа'],
        credentials: [_first, _second],
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: QrTransferPage(
          session: _session,
          repository: repository,
          service: service,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(posts, 0);
    expect(find.text(_first.password), findsNothing);
    await tester.tap(find.byKey(const ValueKey('second')));
    await tester.pump();
    await tester.tap(find.text('Передать аккаунты (1)'));
    await tester.pumpAndSettle();
    expect(posts, 0);
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(posts, 0);
    await tester.tap(find.text('Передать аккаунты (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Подтвердить передачу'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(posts, 1);
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Шифрование и отправка…'),
    );
    expect(button.onPressed, isNull);
    response.complete(http.Response('{"success":true,"message":"ok"}', 200));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Данные отправлены в зашифрованном виде.'),
      findsOneWidget,
    );
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(posts, 1);
  });

  for (final status in [404, 500]) {
    testWidgets('HTTP $status ends transfer without retry', (tester) async {
      var posts = 0;
      final api = QrSessionApi(
        client: MockClient((_) async {
          posts++;
          return http.Response('server failure', status);
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: QrTransferPage(
            session: _session,
            initiallySelected: const {'first'},
            repository: FakeGuestVault(
              const GuestVault(folders: ['Общее'], credentials: [_first]),
            ),
            service: QrTransferService(api: api),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Передать аккаунты (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Подтвердить передачу'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          status == 404 ? 'Сессия не найдена' : 'Сервер не подтвердил',
        ),
        findsOneWidget,
      );
      expect(find.byType(CheckboxListTile), findsNothing);
      expect(posts, 1);
    });
  }
}

List<int> _decode(String value) => base64Url.decode(base64Url.normalize(value));
