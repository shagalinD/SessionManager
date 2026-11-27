import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../guest/guest_vault_repository.dart';
import '../loading.dart';
import '../local_app_shell.dart';
import '../qr/qr_scan_page.dart';
import '../theme.dart';
import 'account_editor.dart';
import 'account_tile.dart';
import 'folder_editor.dart';
import 'folder_tile.dart';
import 'preview_models.dart';

class HomePage extends StatefulWidget {
  const HomePage({this.repository, super.key});

  final GuestVaultRepository? repository;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final List<PreviewFolder> folders;
  late final List<PreviewAccount> accounts;
  late String selectedFolder;
  late final repository =
      widget.repository ??
      SecureGuestVaultRepository(const FlutterSecureStorage());
  bool loading = false;
  bool saving = false;
  String? loadError;
  bool selecting = false;
  final selectedAccounts = <String>{};

  @override
  void initState() {
    super.initState();
    folders = [const PreviewFolder('Общее', 0)];
    selectedFolder = folders.first.name;
    accounts = [];
    _loadLocal();
  }

  Future<void> _loadLocal() async {
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      final vault = await repository.load();
      if (!mounted) return;
      setState(() {
        folders
          ..clear()
          ..addAll(
            vault.folders.map(
              (name) => PreviewFolder(name, vault.folderIcons[name] ?? 0),
            ),
          );
        if (folders.isEmpty) folders.add(const PreviewFolder('Общее', 0));
        accounts
          ..clear()
          ..addAll(vault.credentials.map(PreviewAccount.fromLocal));
        selectedFolder = folders.first.name;
        loading = false;
      });
    } on Exception {
      if (!mounted) return;
      setState(() {
        loading = false;
        loadError =
            'Не удалось открыть локальное хранилище. Изменение данных заблокировано.';
      });
    }
  }

  Future<bool> _commit(
    List<PreviewFolder> nextFolders,
    List<PreviewAccount> nextAccounts,
  ) async {
    if (saving || loading || loadError != null) return false;
    setState(() => saving = true);
    try {
      await repository.save(
        GuestVault(
          folders: nextFolders.map((item) => item.name).toList(),
          credentials: nextAccounts.map((item) => item.toLocal()).toList(),
          folderIcons: {
            for (final folder in nextFolders) folder.name: folder.icon,
          },
        ),
      );
      if (!mounted) return false;
      setState(() {
        folders
          ..clear()
          ..addAll(nextFolders);
        accounts
          ..clear()
          ..addAll(nextAccounts);
      });
      return true;
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Не удалось сохранить изменения. Прежние данные сохранены.',
            ),
          ),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _createFolder() async {
    final result = await showDialog<FolderDraft>(
      context: context,
      builder: (_) => FolderEditor(accounts: accounts),
    );
    if (!mounted || result == null) return;
    if (folders.any(
      (folder) => folder.name.toLowerCase() == result.name.toLowerCase(),
    )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Папка с таким названием уже есть')),
      );
      return;
    }
    final nextAccounts = [...accounts];
    for (final index in result.accountIndexes) {
      if (index >= 0 && index < nextAccounts.length) {
        nextAccounts[index] = nextAccounts[index].copyWith(folder: result.name);
      }
    }
    final saved = await _commit([
      ...folders,
      PreviewFolder(result.name, result.icon),
    ], nextAccounts);
    if (saved && mounted) setState(() => selectedFolder = result.name);
  }

  Future<void> _editAccount([PreviewAccount? account]) async {
    final result = await showDialog<PreviewAccount>(
      context: context,
      builder: (_) => AccountEditor(account: account, folder: selectedFolder),
    );
    if (!mounted || result == null) return;
    final nextAccounts = [...accounts];
    if (account == null) {
      nextAccounts.add(result);
    } else {
      final index = nextAccounts.indexOf(account);
      if (index >= 0) nextAccounts[index] = result;
    }
    final saved = await _commit([...folders], nextAccounts);
    if (saved && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Аккаунт сохранён локально на устройстве'),
        ),
      );
    }
  }

  Future<void> _deleteAccount(PreviewAccount account) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Удалить аккаунт?'),
        content: Text(
          '«${account.title}» будет удалён из локального хранилища.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _commit([
        ...folders,
      ], accounts.where((item) => item != account).toList());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const LoadingPage();
    if (saving || loadError != null) {
      return LocalAppShell(
        child: Center(
          child: loadError == null
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(loadError!),
                    TextButton(
                      onPressed: _loadLocal,
                      child: const Text('Открыть снова'),
                    ),
                  ],
                ),
        ),
      );
    }
    final visible = accounts
        .where((account) => account.folder == selectedFolder)
        .toList();
    return LocalAppShell(
      footer: _buildActions(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        children: [
          const Text(
            'Локальное хранилище · без регистрации',
            style: TextStyle(color: Palette.muted, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Папки',
                  style: TextStyle(
                    color: Palette.teal,
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _createFolder,
                style: TextButton.styleFrom(
                  backgroundColor: const Color(0xFFDDF5F5),
                  foregroundColor: Palette.muted,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 12,
                  ),
                ),
                icon: const Icon(Icons.add),
                label: const Text('Создать папку'),
              ),
            ],
          ),
          const SizedBox(height: 22),
          for (final folder in folders) ...[
            FolderTile(
              folder: folder,
              selected: selectedFolder == folder.name,
              count: accounts
                  .where((account) => account.folder == folder.name)
                  .length,
              onTap: () => setState(() => selectedFolder = folder.name),
            ),
            const SizedBox(height: 12),
          ],
          if (visible.isNotEmpty) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton(
                onPressed: () => setState(() {
                  selecting = !selecting;
                  selectedAccounts.clear();
                }),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Palette.teal,
                  side: const BorderSide(color: Color(0xFFD3EEEE), width: 2),
                ),
                child: Text(selecting ? 'ОТМЕНА' : 'ВЫБРАТЬ ПРОФИЛИ'),
              ),
            ),
            const SizedBox(height: 14),
            for (final account in visible) ...[
              AccountTile(
                account: account,
                selecting: selecting,
                selected: selectedAccounts.contains(account.id),
                onSelect: () => setState(
                  () => selectedAccounts.contains(account.id)
                      ? selectedAccounts.remove(account.id)
                      : selectedAccounts.add(account.id),
                ),
                onEdit: () => _editAccount(account),
                onDelete: () => _deleteAccount(account),
              ),
              const SizedBox(height: 18),
            ],
          ],
          if (selecting && selectedAccounts.isNotEmpty)
            Text(
              '${selectedAccounts.length} выбрано для QR-передачи',
              style: const TextStyle(color: Palette.teal),
            ),
        ],
      ),
    );
  }

  Widget _buildActions() => Row(
    children: [
      Expanded(
        child: Tooltip(
          message: 'Добавить аккаунт',
          child: FilledButton.icon(
            onPressed: () => _editAccount(),
            icon: const Icon(Icons.add),
            label: const Text('Добавить аккаунт'),
          ),
        ),
      ),
      const SizedBox(width: 16),
      IconButton.filled(
        tooltip: 'Сканировать QR-код',
        onPressed: _scanQr,
        icon: const Icon(Icons.qr_code_scanner),
      ),
    ],
  );

  void _scanQr() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => QrScanPage(initiallySelected: {...selectedAccounts}),
      ),
    );
  }
}
