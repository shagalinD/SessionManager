import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:pointycastle/export.dart' as pc;

import 'qr_session_api.dart';
import 'qr_session_link.dart';

/// The confirmed QR E2E format; HTTP field names come from Swagger.
/// No private key or plaintext is persisted or sent to [QrSessionApi].
class QrCredentialCrypto {
  QrCredentialCrypto()
    : _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32),
      _aes = AesGcm.with256bits();

  final Hkdf _hkdf;
  final AesGcm _aes;

  static const version = '1';

  Future<EncryptedCredential> encrypt({
    required QrSessionLink session,
    required QrPlainCredential credential,
  }) async {
    final browserBytes = _decodePublicKey(session.browserPublicKey);
    final domain = pc.ECDomainParameters('secp256r1');
    // PointyCastle accepts encoded points without full on-curve validation.
    // Reject attacker-controlled QR points before ECDH.
    final x = _bytesToBigInt(browserBytes.sublist(1, 33));
    final y = _bytesToBigInt(browserBytes.sublist(33, 65));
    const primeHex =
        'ffffffff00000001000000000000000000000000ffffffffffffffffffffffff';
    final prime = BigInt.parse(primeHex, radix: 16);
    final a = domain.curve.a!.toBigInteger()!;
    final b = domain.curve.b!.toBigInteger()!;
    if (x >= prime ||
        y >= prime ||
        (y * y) % prime != (x * x * x + a * x + b) % prime) {
      throw const FormatException('Ключ браузера не принадлежит P-256');
    }
    final browserPoint = domain.curve.decodePoint(browserBytes);
    if (browserPoint == null || browserPoint.isInfinity) {
      throw const FormatException('Некорректный ключ браузера');
    }
    final random = pc.FortunaRandom()..seed(pc.KeyParameter(_secureBytes(32)));
    final generator = pc.ECKeyGenerator()
      ..init(
        pc.ParametersWithRandom(pc.ECKeyGeneratorParameters(domain), random),
      );
    final phoneKeyPair = generator.generateKeyPair();
    final phonePublicKey = _encode(phoneKeyPair.publicKey.Q!.getEncoded(false));
    final agreement = pc.ECDHBasicAgreement()..init(phoneKeyPair.privateKey);
    final shared = agreement.calculateAgreement(
      pc.ECPublicKey(browserPoint, domain),
    );
    final key = await _hkdf.deriveKey(
      secretKey: SecretKey(_bigIntToFixedBytes(shared, 32)),
      nonce: utf8.encode(session.sessionId),
      info: utf8.encode('qrpass-v1${session.browserPublicKey}$phonePublicKey'),
    );
    // The package creates a fresh random 96-bit nonce when omitted.
    final box = await _aes.encrypt(
      utf8.encode(jsonEncode(credential.toJson())),
      secretKey: key,
      aad: utf8.encode('${session.sessionId}$version'),
    );
    // PointyCastle private keys are immutable BigInts: zeroization cannot be
    // guaranteed, so this ephemeral key pair stays scoped to one credential.
    return EncryptedCredential(
      version: version,
      phonePublicKey: phonePublicKey,
      nonce: _encode(box.nonce),
      // Web Crypto AES-GCM returns ciphertext followed by the 16-byte tag.
      ciphertext: _encode([...box.cipherText, ...box.mac.bytes]),
    );
  }

  static List<int> _decodePublicKey(String value) {
    late final List<int> bytes;
    try {
      bytes = base64Url.decode(base64Url.normalize(value));
    } on FormatException {
      throw const FormatException('Некорректный ключ браузера');
    }
    if (bytes.length != 65 || bytes.first != 4) {
      throw const FormatException('Ожидается открытый ключ P-256 SEC1');
    }
    return bytes;
  }

  static Uint8List _secureBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => random.nextInt(256)),
    );
  }

  static List<int> _bigIntToFixedBytes(BigInt value, int length) {
    final result = List<int>.filled(length, 0);
    var remaining = value;
    for (var i = length - 1; i >= 0; i--) {
      result[i] = (remaining & BigInt.from(0xff)).toInt();
      remaining >>= 8;
    }
    if (remaining != BigInt.zero) {
      throw const FormatException('Некорректный общий секрет');
    }
    return result;
  }

  static BigInt _bytesToBigInt(List<int> bytes) {
    var result = BigInt.zero;
    for (final byte in bytes) {
      result = (result << 8) | BigInt.from(byte);
    }
    return result;
  }

  static String _encode(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');
}

class QrPlainCredential {
  const QrPlainCredential({
    required this.url,
    required this.login,
    required this.password,
    required this.timestamp,
  });

  final String url;
  final String login;
  final String password;
  final int timestamp;

  Map<String, Object> toJson() => {
    'url': url,
    'login': login,
    'password': password,
    'ts': timestamp,
  };
}
