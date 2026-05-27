import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:provider/provider.dart';

import '../../../core/network/device_address.dart';
import '../../server/local_http_server.dart';
import '../domain/credential.dart';
import '../domain/credentials_repository.dart';
import 'add_credential_screen.dart';
import 'credentials_notifier.dart';
import '../../qr/presentation/qr_scan_screen.dart';

class CredentialsListScreen extends StatelessWidget {
  const CredentialsListScreen({super.key});

  /// HTTP к Mac по Wi‑Fi: явные таймауты (иначе iOS часто даёт Operation timed out).
  static Future<http.Response> _postToLan(
    Uri uri, {
    required Map<String, String> headers,
    required String body,
  }) async {
    final socket = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    final client = IOClient(socket);
    try {
      return await client
          .post(uri, headers: headers, body: body)
          .timeout(const Duration(seconds: 25));
    } finally {
      client.close();
    }
  }

  static String _networkErrorHint(Object e, String host) {
    final t = e.toString().toLowerCase();
    if (e is TimeoutException ||
        t.contains('timeout') ||
        t.contains('timed out')) {
      return 'Таймаут до $host. Проверьте: 1) Mac и iPhone в одной Wi‑Fi без «гостевой изоляции» '
          '2) на Mac: Системные настройки → Сеть → Файрвол — разрешите node/терминалу входящие на порт 8081 '
          '3) iPhone: Настройки → Конфиденциальность → Локальная сеть — включите Session Manager '
          '4) IP в QR = IP Mac в Wi‑Fi (ifconfig / «Подробнее» у Wi‑Fi).';
    }
    if (t.contains('failed host lookup') || t.contains('no address')) {
      return 'Не удалось разрешить имя хоста для $host.';
    }
    if (t.contains('network is unreachable')) {
      return 'Сеть недоступна. Wi‑Fi включён?';
    }
    return e.toString();
  }

  /// Встроенный Shelf на этом устройстве: в QR указан IP телефона в Wi‑Fi, либо loopback
  /// только на симуляторе (нет реального Wi‑Fi IP). Нельзя считать 127.0.0.1 «телефоном»,
  /// если телефон в сети — иначе POST уйдёт на Shelf, а Node на ПК не получит данные.
  static bool _isPhoneAsServerHost(String host, String? phoneWifiIpv4) {
    final h = host.toLowerCase();
    if (phoneWifiIpv4 != null &&
        phoneWifiIpv4.isNotEmpty &&
        h == phoneWifiIpv4.toLowerCase()) {
      return true;
    }
    if (h == '127.0.0.1' || h == 'localhost' || h == '::1') {
      return phoneWifiIpv4 == null || phoneWifiIpv4.isEmpty;
    }
    return false;
  }

  Future<void> _sendViaLocalHttp(BuildContext context, String accountId) async {
    final server = context.read<LocalHttpServer>();
    final sessionFlow = context.read<SessionFlowNotifier>();
    final repository = context.read<CredentialsRepository>();
    final device = context.read<DeviceAddressService>();

    final cred = await repository.getDecryptedById(accountId);
    if (cred == null || cred.password == null) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось прочитать учётную запись.')),
      );
      return;
    }

    final phoneIp = await device.getWifiIpv4();
    final origin = sessionFlow.relayOrigin;
    final sessionId = sessionFlow.pendingSessionId;

    final useRelayToPc =
        sessionId != null &&
        origin != null &&
        !_isPhoneAsServerHost(origin.host, phoneIp);

    if (useRelayToPc) {
      final hostLower = origin.host.toLowerCase();
      if ((hostLower == '127.0.0.1' || hostLower == 'localhost') &&
          phoneIp != null &&
          phoneIp.isNotEmpty) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'В QR указан 127.0.0.1 — с телефона сервер на компьютере так не найти. '
              'На ПК в настройках расширения выставьте relay URL: http://<IP_этого_Mac_в_Wi‑Fi>:8081, '
              'перезагрузите страницу и отсканируйте новый QR.',
            ),
            duration: Duration(seconds: 12),
          ),
        );
        return;
      }
      final uri = origin.replace(
        path: '/request',
        queryParameters: {'session': sessionId},
      );
      try {
        final siteUrl = cred.url.trim();
        if (siteUrl.isEmpty) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'У этой записи нет URL в приложении. Откройте «+», добавьте запись заново с полем URL '
                'или отредактируйте сохранённые данные.',
              ),
              duration: Duration(seconds: 10),
            ),
          );
          return;
        }
        final response = await _postToLan(
          uri,
          headers: {'Content-Type': 'application/json; charset=utf-8'},
          body: jsonEncode({
            'url': siteUrl,
            'service_name': cred.serviceName,
            'login': cred.login.trim(),
            'password': cred.password,
          }),
        );
        if (!context.mounted) return;
        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Данные отправлены на ПК. Страница в браузере подхватит их по сессии.',
              ),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('HTTP ${response.statusCode}: ${response.body}'),
            ),
          );
        }
      } on SocketException catch (e) {
        if (!context.mounted) return;
        final os = e.osError;
        final refused = os?.errorCode == 61 || os?.errorCode == 111;
        final msg = refused
            ? 'Порт закрыт: ${uri.host}:${uri.port}. Запущен node server.js на Mac? Файрвол не блокирует 8081?'
            : _networkErrorHint(e, uri.host);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), duration: const Duration(seconds: 12)),
        );
      } catch (e) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_networkErrorHint(e, uri.host)),
            duration: const Duration(seconds: 14),
          ),
        );
      }
      return;
    }

    if (!server.isRunning) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Локальный HTTP-сервер не запущен. Полный перезапуск приложения.',
          ),
        ),
      );
      return;
    }
    final uri = server.credentialsUri();
    try {
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'account_id': accountId}),
      );
      if (!context.mounted) return;
      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Отправлено только на HTTP-сервер в этом приложении (не Node на ПК). '
              'Для релея на компьютер отсканируйте QR с IP ПК в Wi‑Fi.',
            ),
            duration: Duration(seconds: 8),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('HTTP ${response.statusCode}: ${response.body}'),
          ),
        );
      }
    } on SocketException catch (e) {
      if (!context.mounted) return;
      final os = e.osError;
      final refused = os?.errorCode == 61 || os?.errorCode == 111;
      final msg = refused
          ? 'Никто не слушает ${uri.host}:${uri.port}. '
                'Часто порт 8080 занят (остановите node server.js на Mac при работе в iOS Simulator) '
                'или сделайте полный stop приложения и запуск снова.'
          : 'Сеть: $e';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), duration: const Duration(seconds: 8)),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Request failed: $e')));
    }
  }

  Future<void> _sendAllViaRelay(BuildContext context) async {
    final sessionFlow = context.read<SessionFlowNotifier>();
    final repository = context.read<CredentialsRepository>();
    final device = context.read<DeviceAddressService>();

    final origin = sessionFlow.relayOrigin;
    final sessionId = sessionFlow.pendingSessionId;
    if (origin == null || sessionId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Сначала отсканируйте QR расширения.')),
      );
      return;
    }

    final phoneIp = await device.getWifiIpv4();
    if (_isPhoneAsServerHost(origin.host, phoneIp)) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'QR указывает на это устройство. Нужен QR с relay на Mac/ПК.',
          ),
        ),
      );
      return;
    }

    final uri = origin.replace(
      path: '/request',
      queryParameters: {'session': sessionId},
    );
    final credentials = await repository.listDecrypted();
    final ready = credentials
        .where((c) => c.url.trim().isNotEmpty && (c.password ?? '').isNotEmpty)
        .toList();

    if (ready.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Нет записей с URL, логином и паролем для отправки.'),
        ),
      );
      return;
    }

    var sent = 0;
    try {
      for (final cred in ready) {
        final response = await _postToLan(
          uri,
          headers: {'Content-Type': 'application/json; charset=utf-8'},
          body: jsonEncode({
            'url': cred.url.trim(),
            'service_name': cred.serviceName,
            'login': cred.login.trim(),
            'password': cred.password,
          }),
        );
        if (response.statusCode != 200) {
          throw HttpException(
            'HTTP ${response.statusCode}: ${response.body}',
            uri: uri,
          );
        }
        sent += 1;
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Отправлено записей на расширение: $sent.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_networkErrorHint(e, uri.host)),
          duration: const Duration(seconds: 12),
        ),
      );
    }
  }

  void _showCredentialActions(
    BuildContext context,
    Credential c,
    SessionFlowNotifier session,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                contentPadding: EdgeInsets.symmetric(
                  vertical: 5,
                  horizontal: 10,
                ),
                shape: BeveledRectangleBorder(),

                title: Text(
                  c.serviceName ?? c.url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  c.serviceName == null ? c.login : '${c.login}\n${c.url}',
                ),
                isThreeLine: c.serviceName != null,
              ),
              ListTile(
                contentPadding: EdgeInsets.symmetric(
                  vertical: 5,
                  horizontal: 10,
                ),
                shape: BeveledRectangleBorder(),

                leading: const Icon(Icons.send),
                title: Text(
                  session.pendingSessionId != null
                      ? 'Отправить на сервер (Mac)'
                      : 'Локальный тест (только это устройство)',
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _sendViaLocalHttp(context, c.id);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.symmetric(
                  vertical: 5,
                  horizontal: 10,
                ),
                shape: BeveledRectangleBorder(),
                leading: Icon(
                  Icons.delete_outline,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(
                  'Delete',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (dCtx) => AlertDialog(
                      title: const Text('Delete credential?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dCtx, false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(dCtx, true),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true && context.mounted) {
                    await context.read<CredentialsNotifier>().delete(c.id);
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Session Manager'),
        actions: [
          IconButton(
            tooltip: 'Scan QR',
            onPressed: () async {
              final device = context.read<DeviceAddressService>();
              final scanned = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => QrScanScreen(deviceAddress: device),
                ),
              );
              if (!context.mounted) return;
              if (scanned == true) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Сессия сохранена. Нажмите «Отправить все» или выберите одну запись. '
                      'Если списка нет — сначала «+» и добавьте логин/пароль.',
                    ),
                    duration: Duration(seconds: 9),
                  ),
                );
              }
            },
            icon: const Icon(Icons.qr_code_scanner),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0C172D), Color(0xFF141E39)],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Consumer<CredentialsNotifier>(
            builder: (context, notifier, _) {
              if (notifier.loading && notifier.items.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              if (notifier.error != null) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(notifier.error!, textAlign: TextAlign.center),
                  ),
                );
              }
              final session = context.watch<SessionFlowNotifier>();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 70),
                  _OverviewCard(theme: theme),
                  if (session.pendingSessionId != null)
                    _SessionBannerCard(
                      theme: theme,
                      pendingSessionId: session.pendingSessionId!,
                      onSendAll: () => _sendAllViaRelay(context),
                      onClear: () => session.clearSession(),
                    ),
                  Expanded(
                    child: notifier.items.isEmpty
                        ? _EmptyCredentialsView(
                            theme: theme,
                            hasPendingSession: session.pendingSessionId != null,
                            onAdd: () async {
                              await Navigator.of(context).push<void>(
                                MaterialPageRoute(
                                  builder: (_) => const AddCredentialScreen(),
                                ),
                              );
                            },
                          )
                        : _CredentialListView(
                            theme: theme,
                            items: notifier.items,
                            session: session,
                            onSelect: (credential, sessionFlow) =>
                                _showCredentialActions(
                                  context,
                                  credential,
                                  sessionFlow,
                                ),
                            onDelete: (credentialId) => context
                                .read<CredentialsNotifier>()
                                .delete(credentialId),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => const AddCredentialScreen()),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('Добавить'),
      ),
    );
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 24, 8, 12),
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Управление сессиями',
                      style: theme.textTheme.headlineLarge,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Сканируйте QR, добавляйте записи и отправляйте данные безопасно.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Icon(Icons.lock, size: 32, color: theme.colorScheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionBannerCard extends StatelessWidget {
  const _SessionBannerCard({
    required this.theme,
    required this.pendingSessionId,
    required this.onSendAll,
    required this.onClear,
  });

  final ThemeData theme;
  final String pendingSessionId;
  final VoidCallback onSendAll;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        elevation: 3,
        // shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.link),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Сессия: $pendingSessionId',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Нажмите «Отправить все» или выберите одну запись. Один скан QR данные на Mac не передаёт.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  FilledButton(
                    onPressed: onSendAll,
                    child: const Text('Отправить все'),
                  ),
                  OutlinedButton(
                    onPressed: onClear,
                    child: const Text('Сбросить'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyCredentialsView extends StatelessWidget {
  const _EmptyCredentialsView({
    required this.theme,
    required this.hasPendingSession,
    required this.onAdd,
  });

  final ThemeData theme;
  final bool hasPendingSession;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              hasPendingSession
                  ? 'Нет учётных записей. Нажмите «+», добавьте логин/пароль, затем вернитесь к этой сессии и нажмите «Отправить все».'
                  : 'Нет записей. Нажмите «+», чтобы добавить.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: onAdd,
              child: const Text('Добавить запись'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CredentialListView extends StatelessWidget {
  const _CredentialListView({
    required this.theme,
    required this.items,
    required this.session,
    required this.onSelect,
    required this.onDelete,
  });

  final ThemeData theme;
  final List<Credential> items;
  final SessionFlowNotifier session;
  final void Function(Credential credential, SessionFlowNotifier session)
  onSelect;
  final void Function(String credentialId) onDelete;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final credential = items[index];
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Dismissible(
            key: ValueKey(credential.id),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 20),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                Icons.delete,
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
            onDismissed: (_) => onDelete(credential.id),
            child: _CredentialItem(
              credential: credential,
              theme: theme,
              onTap: () => onSelect(credential, session),
              onDelete: () => onDelete(credential.id),
            ),
          ),
        );
      },
    );
  }
}

class _CredentialItem extends StatelessWidget {
  const _CredentialItem({
    required this.credential,
    required this.theme,
    required this.onTap,
    required this.onDelete,
  });

  final Credential credential;
  final ThemeData theme;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ListTile(
        horizontalTitleGap: 5,
        contentPadding: EdgeInsets.symmetric(vertical: 0, horizontal: 15),
        title: Text(
          credential.serviceName ?? credential.url,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleLarge,
        ),
        subtitle: Text(
          credential.serviceName == null
              ? credential.login
              : '${credential.login}\n${credential.url}',
          style: theme.textTheme.bodyMedium,
        ),
        isThreeLine: credential.serviceName != null,
        trailing: Icon(
          Icons.chevron_right,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        onTap: onTap,
      ),
    );
  }
}
