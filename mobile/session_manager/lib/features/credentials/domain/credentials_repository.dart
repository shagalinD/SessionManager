import 'credential.dart';

abstract class CredentialsRepository {
  Future<List<Credential>> listWithoutPasswords();

  Future<List<Credential>> listDecrypted();

  Future<Credential?> getDecryptedById(String id);

  Future<void> upsert({
    required String url,
    required String login,
    required String password,
    String? serviceName,
    String? id,
  });

  Future<void> delete(String id);
}
