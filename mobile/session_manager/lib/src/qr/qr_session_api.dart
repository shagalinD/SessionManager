import 'dart:convert';

import 'package:http/http.dart' as http;

/// Transport for the encrypted QR session payload described by Swagger.
/// This client does not accept plaintext credentials.
class QrSessionApi {
  QrSessionApi({http.Client? client, Uri? origin})
    : _client = client ?? http.Client(),
      _ownsClient = client == null,
      _origin = origin ?? Uri.parse('https://qrpass.tech') {
    if (_origin.scheme != 'https' || _origin.host.isEmpty) {
      throw ArgumentError.value(_origin, 'origin', 'HTTPS is required');
    }
  }

  final http.Client _client;
  final bool _ownsClient;
  final Uri _origin;

  void close() {
    if (_ownsClient) _client.close();
  }

  Uri _endpoint(String path, [Map<String, String>? query]) =>
      _origin.replace(path: path, queryParameters: query);

  Future<QrCreatedSession> createSession() async {
    final response = await _client
        .post(_endpoint('/v1/api/session'))
        .timeout(const Duration(seconds: 15));
    _checkStatus(response);
    final data = _jsonObject(response.body);
    return QrCreatedSession(
      sessionId: _string(data, 'session_id'),
      link: _string(data, 'link'),
      expiresIn: _integer(data, 'expires_in'),
    );
  }

  Future<QrPostResult> postCredentials({
    required String sessionId,
    required List<EncryptedCredential> credentials,
  }) async {
    if (sessionId.isEmpty || credentials.isEmpty) {
      throw ArgumentError('A session and encrypted credentials are required');
    }
    final response = await _client
        .post(
          _endpoint('/v1/api/credentials', {'session': sessionId}),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(credentials.map((item) => item.toJson()).toList()),
        )
        .timeout(const Duration(seconds: 15));
    _checkStatus(response);
    final data = _jsonObject(response.body);
    final success = data['success'];
    if (success is! bool) throw const FormatException('Invalid API response');
    return QrPostResult(success: success, message: _string(data, 'message'));
  }

  Future<QrReceivedCredentials> getCredentials(String sessionId) async {
    if (sessionId.isEmpty) throw ArgumentError.value(sessionId, 'sessionId');
    final response = await _client
        .get(_endpoint('/v1/api/credentials', {'session': sessionId}))
        .timeout(const Duration(seconds: 15));
    _checkStatus(response);
    final data = _jsonObject(response.body);
    final raw = data['credentials'];
    if (raw is! List) throw const FormatException('Invalid API response');
    return QrReceivedCredentials(
      credentials: raw.map(EncryptedCredential.fromJson).toList(),
      count: _integer(data, 'count'),
      expiresIn: _integer(data, 'expires_in'),
    );
  }

  static void _checkStatus(http.Response response) {
    if (response.statusCode != 200) {
      // Do not include the body: server errors may contain sensitive data.
      throw QrApiException(response.statusCode);
    }
  }

  static Map<String, dynamic> _jsonObject(String body) {
    final value = jsonDecode(body);
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid API response');
    }
    return value;
  }

  static String _string(Map<String, dynamic> value, String key) {
    final result = value[key];
    if (result is! String) throw const FormatException('Invalid API response');
    return result;
  }

  static int _integer(Map<String, dynamic> value, String key) {
    final result = value[key];
    if (result is! int) throw const FormatException('Invalid API response');
    return result;
  }
}

class QrApiException implements Exception {
  const QrApiException(this.statusCode);
  final int statusCode;

  @override
  String toString() => 'QR API returned HTTP $statusCode';
}

class QrCreatedSession {
  const QrCreatedSession({
    required this.sessionId,
    required this.link,
    required this.expiresIn,
  });
  final String sessionId;
  final String link;
  final int expiresIn;
}

class EncryptedCredential {
  const EncryptedCredential({
    required this.version,
    required this.phonePublicKey,
    required this.nonce,
    required this.ciphertext,
  });

  final String version;
  final String phonePublicKey;
  final String nonce;
  final String ciphertext;

  Map<String, String> toJson() => {
    'version': version,
    'phone_pub': phonePublicKey,
    'nonce': nonce,
    'ciphertext': ciphertext,
  };

  static EncryptedCredential fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid encrypted credential');
    }
    String read(String key) {
      final item = value[key];
      if (item is! String) {
        throw const FormatException('Invalid encrypted credential');
      }
      return item;
    }

    return EncryptedCredential(
      version: read('version'),
      phonePublicKey: read('phone_pub'),
      nonce: read('nonce'),
      ciphertext: read('ciphertext'),
    );
  }
}

class QrPostResult {
  const QrPostResult({required this.success, required this.message});
  final bool success;
  final String message;
}

class QrReceivedCredentials {
  const QrReceivedCredentials({
    required this.credentials,
    required this.count,
    required this.expiresIn,
  });
  final List<EncryptedCredential> credentials;
  final int count;
  final int expiresIn;
}
