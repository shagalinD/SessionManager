import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../guest/guest_vault_repository.dart';
import 'qr_session_api.dart';
import 'qr_session_link.dart';
import 'qr_transfer_service.dart';

class QrTransferPage extends StatefulWidget {
  const QrTransferPage({
    required this.session,
    this.repository,
    this.service,
    this.initiallySelected = const {},
    super.key,
  });

  final QrSessionLink session;
  final GuestVaultRepository? repository;
  final QrTransferService? service;
  final Set<String> initiallySelected;

  @override
  State<QrTransferPage> createState() => _QrTransferPageState();
}

class _QrTransferPageState extends State<QrTransferPage> {
  late final repository =
      widget.repository ??
      SecureGuestVaultRepository(const FlutterSecureStorage());
  late final service = widget.service ?? QrTransferService();
  final selected = <String>{};
  List<GuestCredential> accounts = [];
  bool loading = true;
  bool sending = false;
  bool confirming = false;
  bool finished = false;
  String? loadError;
  String? result;
  String query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    if (widget.service == null) service.close();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      final vault = await repository.load();
      if (!mounted) return;
      setState(() {
        accounts = vault.credentials;
        selected.addAll(
          accounts
              .where(
                (item) =>
                    item.password.isNotEmpty &&
                    widget.initiallySelected.contains(item.id),
              )
              .map((item) => item.id),
        );
        loading = false;
      });
    } on Exception {
      if (!mounted) return;
      setState(() {
        loading = false;
        loadError =
            'Не удалось открыть локальное хранилище. Данные не отправлены.';
      });
    }
  }

  Future<void> _confirmAndSend() async {
    if (sending || confirming || finished || selected.isEmpty) return;
    final chosen = accounts
        .where((item) => selected.contains(item.id))
        .toList();
    setState(() => confirming = true);
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Передать выбранные аккаунты?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Продолжайте, только если QR-код открыт вами в доверенном браузере. Браузер получит логины и пароли этих аккаунтов:',
              ),
              const SizedBox(height: 12),
              for (final item in chosen)
                Text(
                  '${item.title}\n${Uri.tryParse(item.url)?.host ?? item.url} · ${item.login}\n',
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Подтвердить передачу'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() => confirming = false);
    if (approved != true) return;
    setState(() => sending = true);
    String message;
    try {
      await service.send(session: widget.session, credentials: chosen);
      message =
          'Данные отправлены в зашифрованном виде. Продолжите в браузере. Это ещё не подтверждение входа на сайты.';
    } on QrApiException catch (error) {
      message = error.statusCode == 404
          ? 'Сессия не найдена или истекла. Создайте новый QR-код в браузере.'
          : 'Сервер не подтвердил передачу. Не отправляйте повторно в эту сессию — возможны дубликаты. Создайте новый QR-код.';
    } on FormatException {
      message =
          'Передача не завершена: неверный QR-код или ответ сервера. Создайте новую сессию в браузере.';
    } on Exception {
      // A timed-out POST may already have been committed. Never retry it here.
      message =
          'Не удалось подтвердить отправку. Данные могли поступить в браузер. Проверьте его; для новой попытки создайте новый QR-код.';
    }
    if (!mounted) return;
    setState(() {
      sending = false;
      finished = true;
      accounts = [];
      selected.clear();
      result = message;
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !sending,
    child: Scaffold(
      appBar: AppBar(title: const Text('Передача аккаунтов')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : finished
              ? Column(
                  children: [
                    Expanded(
                      child: Center(
                        child: Text(result!, textAlign: TextAlign.center),
                      ),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Закрыть'),
                    ),
                  ],
                )
              : loadError != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(loadError!),
                      TextButton(
                        onPressed: _load,
                        child: const Text('Открыть снова'),
                      ),
                    ],
                  ),
                )
              : _buildSelection(),
        ),
      ),
    ),
  );

  Widget _buildSelection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Выберите локальные аккаунты. Без вашего подтверждения ничего не отправляется.',
      ),
      const SizedBox(height: 16),
      TextField(
        enabled: !sending,
        decoration: const InputDecoration(
          labelText: 'Поиск аккаунтов',
          prefixIcon: Icon(Icons.search),
        ),
        onChanged: (value) =>
            setState(() => query = value.toLowerCase().trim()),
      ),
      const SizedBox(height: 12),
      Expanded(
        child: accounts.isEmpty
            ? const Center(
                child: Text(
                  'Нет локальных аккаунтов. Вернитесь и добавьте аккаунт с паролем в локальном режиме.',
                ),
              )
            : ListView(
                children: [
                  for (final item in accounts)
                    if ('${item.title} ${item.login} ${item.folder}'
                        .toLowerCase()
                        .contains(query))
                      CheckboxListTile(
                        key: ValueKey(item.id),
                        title: Text(item.title),
                        subtitle: Text(
                          '${item.login} · ${item.folder}${item.password.isEmpty ? " · нет пароля" : ""}',
                        ),
                        value: selected.contains(item.id),
                        onChanged:
                            sending || confirming || item.password.isEmpty
                            ? null
                            : (value) => _select(item.id, value),
                      ),
                ],
              ),
      ),
      if (sending)
        const Padding(
          padding: EdgeInsets.all(12),
          child: LinearProgressIndicator(),
        ),
      FilledButton(
        onPressed: sending || confirming || selected.isEmpty
            ? null
            : _confirmAndSend,
        child: Text(
          sending
              ? 'Шифрование и отправка…'
              : 'Передать аккаунты (${selected.length})',
        ),
      ),
    ],
  );

  void _select(String id, bool? value) => setState(() {
    if (value == true) {
      selected.add(id);
    } else {
      selected.remove(id);
    }
  });
}
