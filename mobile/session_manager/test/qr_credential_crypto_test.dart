import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuarpass/src/qr/qr_credential_crypto.dart';
import 'package:kuarpass/src/qr/qr_session_link.dart';
import 'package:pointycastle/export.dart' as pc;

void main() {
  test(
    'browser can derive the same key and decrypt the mobile payload',
    () async {
      final domain = pc.ECDomainParameters('secp256r1');
      final random = pc.FortunaRandom()
        ..seed(
          pc.KeyParameter(
            Uint8List.fromList(
              List<int>.generate(32, (_) => Random.secure().nextInt(256)),
            ),
          ),
        );
      final generator = pc.ECKeyGenerator()
        ..init(
          pc.ParametersWithRandom(pc.ECKeyGeneratorParameters(domain), random),
        );
      final browserKeyPair = generator.generateKeyPair();
      final browserPublicB64 = _encode(
        browserKeyPair.publicKey.Q!.getEncoded(false),
      );
      const sessionId = '0123456789abcdef0123456789abcdef';
      final session = QrSessionLink.parse(
        'https://qrpass.tech/r/$sessionId#k=$browserPublicB64',
      );

      final encrypted = await QrCredentialCrypto().encrypt(
        session: session,
        credential: const QrPlainCredential(
          url: 'https://example.org/login',
          login: 'user@example.org',
          password: 'пароль-тест',
          timestamp: 1234567890,
        ),
      );

      final phoneBytes = _decode(encrypted.phonePublicKey);
      expect(phoneBytes.length, 65);
      expect(phoneBytes.first, 4);
      expect(_decode(encrypted.nonce).length, 12);
      final phonePublic = pc.ECPublicKey(
        domain.curve.decodePoint(phoneBytes),
        domain,
      );
      final shared = (pc.ECDHBasicAgreement()..init(browserKeyPair.privateKey))
          .calculateAgreement(phonePublic);
      final sharedBytes = List<int>.filled(32, 0);
      var value = shared;
      for (var i = 31; i >= 0; i--) {
        sharedBytes[i] = (value & BigInt.from(255)).toInt();
        value >>= 8;
      }
      final key = await Hkdf(hmac: Hmac.sha256(), outputLength: 32).deriveKey(
        secretKey: SecretKey(sharedBytes),
        nonce: utf8.encode(sessionId),
        info: utf8.encode(
          'qrpass-v1$browserPublicB64${encrypted.phonePublicKey}',
        ),
      );
      final combined = _decode(encrypted.ciphertext);
      final box = SecretBox(
        combined.sublist(0, combined.length - 16),
        nonce: _decode(encrypted.nonce),
        mac: Mac(combined.sublist(combined.length - 16)),
      );
      final plaintext = await AesGcm.with256bits().decrypt(
        box,
        secretKey: key,
        aad: utf8.encode('$sessionId${encrypted.version}'),
      );
      expect(jsonDecode(utf8.decode(plaintext)), {
        'url': 'https://example.org/login',
        'login': 'user@example.org',
        'password': 'пароль-тест',
        'ts': 1234567890,
      });
    },
  );

  test('rejects a QR key that is not an uncompressed P-256 point', () {
    final badKey = _encode(List<int>.filled(65, 1));
    expect(
      () => QrSessionLink.parse(
        'https://qrpass.tech/r/0123456789abcdef0123456789abcdef#k=$badKey',
      ),
      throwsFormatException,
    );
  });

  test('rejects an invalid curve point before ECDH', () async {
    final invalidPoint = _encode([4, ...List<int>.filled(64, 1)]);
    final session = QrSessionLink.parse(
      'https://qrpass.tech/r/0123456789abcdef0123456789abcdef#k=$invalidPoint',
    );
    await expectLater(
      QrCredentialCrypto().encrypt(
        session: session,
        credential: const QrPlainCredential(
          url: 'https://example.org',
          login: 'test',
          password: 'secret',
          timestamp: 1,
        ),
      ),
      throwsFormatException,
    );
  });
}

String _encode(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');
List<int> _decode(String value) => base64Url.decode(base64Url.normalize(value));
