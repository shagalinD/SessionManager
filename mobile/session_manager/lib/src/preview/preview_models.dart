import '../guest/guest_vault_repository.dart';

class PreviewFolder {
  const PreviewFolder(this.name, this.icon);

  final String name;
  final int icon;
}

class PreviewAccount {
  const PreviewAccount({
    this.id = '',
    this.password = '',
    required this.title,
    required this.url,
    required this.login,
    this.notes = '',
    required this.folder,
  });

  final String title;
  final String id;
  final String password;
  final String url;
  final String login;
  final String notes;
  final String folder;

  PreviewAccount copyWith({
    String? title,
    String? url,
    String? login,
    String? notes,
    String? folder,
  }) => PreviewAccount(
    id: id,
    password: password,
    title: title ?? this.title,
    url: url ?? this.url,
    login: login ?? this.login,
    notes: notes ?? this.notes,
    folder: folder ?? this.folder,
  );

  factory PreviewAccount.fromLocal(GuestCredential item) => PreviewAccount(
    id: item.id,
    title: item.title,
    url: item.url,
    login: item.login,
    password: item.password,
    notes: item.notes,
    folder: item.folder,
  );

  GuestCredential toLocal() => GuestCredential(
    id: id,
    title: title,
    url: url,
    login: login,
    password: password,
    notes: notes,
    folder: folder,
  );
}
