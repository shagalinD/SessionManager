import '../guest/guest_vault_repository.dart';
import 'qr_credential_crypto.dart';
import 'qr_session_api.dart';
import 'qr_session_link.dart';

/// Encrypts the whole selection before making one non-retried POST.
class QrTransferService {
  QrTransferService({QrSessionApi? api})
    : _api = api ?? QrSessionApi(),
      _ownsApi = api == null;

  final QrSessionApi _api;
  final bool _ownsApi;
  final _crypto = QrCredentialCrypto();

  void close() {
    if (_ownsApi) _api.close();
  }

  Future<void> send({
    required QrSessionLink session,
    required List<GuestCredential> credentials,
  }) async {
    QrSessionLink.parse(
      'https://qrpass.tech/r/${session.sessionId}#k=${session.browserPublicKey}',
    );
    if (credentials.isEmpty ||
        credentials.map((item) => item.id).toSet().length !=
            credentials.length) {
      throw ArgumentError('Select unique local accounts');
    }
    final encrypted = <EncryptedCredential>[];
    for (final item in credentials) {
      if (item.password.isEmpty || item.login.isEmpty) {
        throw const FormatException('Account login and password are required');
      }
      final url = Uri.tryParse(item.url);
      if (url == null ||
          url.scheme != 'https' ||
          url.host.isEmpty ||
          url.userInfo.isNotEmpty) {
        throw const FormatException(
          'Account must have an HTTPS URL without user info',
        );
      }
      encrypted.add(
        await _crypto.encrypt(
          session: session,
          credential: QrPlainCredential(
            url: item.url,
            login: item.login,
            password: item.password,
            timestamp: DateTime.now().millisecondsSinceEpoch,
          ),
        ),
      );
    }
    final result = await _api.postCredentials(
      sessionId: session.sessionId,
      credentials: encrypted,
    );
    if (!result.success) throw const QrTransferNotConfirmed();
  }
}

class QrTransferNotConfirmed implements Exception {
  const QrTransferNotConfirmed();
}
