import 'dart:convert';

/// QR format confirmed by the backend/browser team.
class QrSessionLink {
  const QrSessionLink({
    required this.sessionId,
    required this.browserPublicKey,
  });

  final String sessionId;
  final String browserPublicKey;

  static QrSessionLink parse(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'qrpass.tech' ||
        uri.hasPort ||
        uri.userInfo.isNotEmpty ||
        uri.query.isNotEmpty ||
        uri.pathSegments.length != 2 ||
        uri.pathSegments.first != 'r') {
      throw const FormatException('Это не QR-код сессии КуарПасс');
    }

    final sessionId = uri.pathSegments.last;
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(sessionId)) {
      throw const FormatException('Некорректный идентификатор сессии');
    }

    if (!uri.fragment.startsWith('k=') || uri.fragment.contains('&')) {
      throw const FormatException('В QR-коде нет ключа браузера');
    }
    final publicKey = uri.fragment.substring(2);
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(publicKey)) {
      throw const FormatException('Некорректный ключ браузера');
    }
    try {
      final keyBytes = base64Url.decode(base64Url.normalize(publicKey));
      if (keyBytes.length != 65 || keyBytes.first != 4) {
        throw const FormatException('Ожидается открытый ключ P-256 SEC1');
      }
      if (base64Url.encode(keyBytes).replaceAll('=', '') != publicKey) {
        throw const FormatException('Неканонический ключ браузера');
      }
    } on FormatException {
      throw const FormatException('Некорректный ключ браузера');
    }
    return QrSessionLink(sessionId: sessionId, browserPublicKey: publicKey);
  }
}
