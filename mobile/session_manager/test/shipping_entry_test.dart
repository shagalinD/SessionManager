import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuarpass/main.dart';
import 'package:kuarpass/src/guest/guest_vault_repository.dart';

import 'fake_guest_vault.dart';

void main() {
  testWidgets('cold start opens only local accounts, without login or demos', (
    tester,
  ) async {
    await tester.pumpWidget(KuarPassApp(repository: FakeGuestVault()));
    await tester.pumpAndSettle();
    expect(find.text('Локальное хранилище · без регистрации'), findsOneWidget);
    expect(find.text('Общее'), findsOneWidget);
    expect(find.byTooltip('Добавить аккаунт'), findsOneWidget);
    expect(find.byTooltip('Сканировать QR-код'), findsOneWidget);
    for (final label in [
      'Вход в аккаунт',
      'Регистрация',
      'Войти',
      'Подписка',
      'Google Workspace',
      'Журнал активности',
    ]) {
      expect(find.text(label), findsNothing);
    }
    expect(find.byIcon(Icons.person), findsNothing);
    expect(find.byIcon(Icons.paid_outlined), findsNothing);
    expect(find.byIcon(Icons.science_outlined), findsNothing);
  });

  testWidgets('restart reads existing local data without auth', (tester) async {
    final repository = FakeGuestVault(
      const GuestVault(
        folders: ['Общее'],
        credentials: [
          GuestCredential(
            id: 'local',
            title: 'Мой аккаунт',
            url: 'https://example.org',
            login: 'local-user',
            password: 'not-for-display',
            folder: 'Общее',
          ),
        ],
      ),
    );
    await tester.pumpWidget(KuarPassApp(repository: repository));
    await tester.pumpAndSettle();
    expect(find.text('Мой аккаунт'), findsOneWidget);
    expect(find.text('not-for-display'), findsNothing);
    expect(repository.saves, 0);
  });

  testWidgets('storage error does not redirect to authentication', (
    tester,
  ) async {
    await tester.pumpWidget(
      KuarPassApp(repository: FakeGuestVault()..failLoad = true),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Изменение данных заблокировано'),
      findsOneWidget,
    );
    expect(find.text('Войти'), findsNothing);
  });

  test(
    'shipping Dart entry graph excludes auth and prototype-only screens',
    () {
      final visited = <String>{};
      final imports = RegExp(r'''(?:import|export|part)\s+['"]([^'"]+)['"]''');
      void visit(File file) {
        final path = file.absolute.uri.normalizePath().toFilePath();
        if (!visited.add(path)) return;
        for (final match in imports.allMatches(file.readAsStringSync())) {
          final target = match.group(1)!;
          if (target.startsWith('package:kuarpass/')) {
            visit(File('lib/${target.substring('package:kuarpass/'.length)}'));
          } else if (!target.contains(':')) {
            visit(File.fromUri(file.uri.resolve(target)));
          }
        }
      }

      visit(File('lib/main.dart'));
      for (final path in visited) {
        expect(path, isNot(contains('/auth/')));
        for (final file in [
          'preview_shell.dart',
          'profile_page.dart',
          'files_page.dart',
          'subscription_page.dart',
          'scan_dialog.dart',
          'activity_journal.dart',
        ]) {
          expect(path, isNot(endsWith('/$file')));
        }
      }
    },
  );
}
