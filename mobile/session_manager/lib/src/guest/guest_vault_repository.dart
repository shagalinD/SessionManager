import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class GuestCredential {
  const GuestCredential({
    required this.id,
    required this.title,
    required this.url,
    required this.login,
    required this.password,
    required this.folder,
    this.notes = '',
  });

  final String id;
  final String title;
  final String url;
  final String login;
  final String password;
  final String folder;
  final String notes;

  GuestCredential copyWith({
    String? title,
    String? url,
    String? login,
    String? password,
    String? folder,
    String? notes,
  }) => GuestCredential(
    id: id,
    title: title ?? this.title,
    url: url ?? this.url,
    login: login ?? this.login,
    password: password ?? this.password,
    folder: folder ?? this.folder,
    notes: notes ?? this.notes,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'url': url,
    'login': login,
    'password': password,
    'folder': folder,
    'notes': notes,
  };

  static GuestCredential fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid credential record');
    }
    String requiredString(String key) {
      final field = value[key];
      if (field is! String) {
        throw FormatException('Invalid credential field: $key');
      }
      return field;
    }

    return GuestCredential(
      id: requiredString('id'),
      title: requiredString('title'),
      url: requiredString('url'),
      login: requiredString('login'),
      password: requiredString('password'),
      folder: requiredString('folder'),
      notes: requiredString('notes'),
    );
  }
}

class GuestVault {
  const GuestVault({
    required this.folders,
    required this.credentials,
    this.folderIcons = const {},
  });

  final List<String> folders;
  final List<GuestCredential> credentials;
  final Map<String, int> folderIcons;

  static const empty = GuestVault(folders: ['Общее'], credentials: []);

  String encode() => jsonEncode({
    'version': 1,
    'folders': folders,
    'folder_icons': folderIcons,
    'credentials': credentials
        .map((credential) => credential.toJson())
        .toList(),
  });

  static GuestVault decode(String encoded) {
    final parsed = jsonDecode(encoded);
    if (parsed is! Map<String, dynamic> || parsed['version'] != 1) {
      throw const FormatException('Unsupported guest vault format');
    }
    final rawFolders = parsed['folders'];
    final rawCredentials = parsed['credentials'];
    final rawIcons = parsed['folder_icons'];
    final icons = <String, int>{};
    if (rawIcons is Map<String, dynamic>) {
      for (final entry in rawIcons.entries) {
        final icon = entry.value;
        if (icon is int && icon >= 0 && icon <= 6) icons[entry.key] = icon;
      }
    }
    if (rawFolders is! List ||
        rawCredentials is! List ||
        rawFolders.any((folder) => folder is! String)) {
      throw const FormatException('Invalid guest vault data');
    }
    return GuestVault(
      folders: [
        for (final folder in rawFolders)
          if (folder is String) folder,
      ],
      credentials: rawCredentials.map(GuestCredential.fromJson).toList(),
      folderIcons: icons,
    );
  }
}

abstract interface class GuestVaultRepository {
  Future<bool> isGuestActive();
  Future<void> enterGuestMode();
  Future<void> leaveGuestMode();
  Future<GuestVault> load();
  Future<void> save(GuestVault vault);
}

class SecureGuestVaultRepository implements GuestVaultRepository {
  SecureGuestVaultRepository(this.storage);

  final FlutterSecureStorage storage;
  static const _modeKey = 'guest_mode_v1';
  static const _vaultKey = 'guest_vault_v1';

  @override
  Future<bool> isGuestActive() async =>
      await storage.read(key: _modeKey) == '1';

  @override
  Future<void> enterGuestMode() async {
    // Preserve an existing guest vault when returning from the login screen.
    if (await storage.read(key: _vaultKey) == null) {
      await save(GuestVault.empty);
    }
    await storage.write(key: _modeKey, value: '1');
  }

  @override
  Future<void> leaveGuestMode() => storage.delete(key: _modeKey);

  @override
  Future<GuestVault> load() async {
    final encoded = await storage.read(key: _vaultKey);
    if (encoded == null) return GuestVault.empty;
    return GuestVault.decode(encoded);
  }

  @override
  Future<void> save(GuestVault vault) =>
      storage.write(key: _vaultKey, value: vault.encode());
}

final guestVaultRepositoryProvider = Provider<GuestVaultRepository>(
  (_) => SecureGuestVaultRepository(const FlutterSecureStorage()),
);

String newGuestCredentialId() {
  final random = Random.secure();
  return base64UrlEncode(
    List<int>.generate(16, (_) => random.nextInt(256)),
  ).replaceAll('=', '');
}
