import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuarpass/src/preview/home_page.dart';
import 'fake_guest_vault.dart';
import 'package:kuarpass/src/guest/guest_vault_repository.dart';

void main() {
  testWidgets('folder dialog selects accounts and moves them into new folder', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: HomePage(repository: _savedAccounts())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать папку'));
    await tester.pumpAndSettle();
    expect(find.text('Добавление папки'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Учёба');
    await tester.tap(find.text('Добавить аккаунты'));
    await tester.pumpAndSettle();
    expect(find.text('Выберите аккаунты'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'GitHub');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(CheckboxListTile, 'GitHub'), findsOneWidget);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'GitHub'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Добавить аккаунты (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Выбрано: 1'), findsOneWidget);
    await tester.tap(find.text('Сохранить папку'));
    await tester.pumpAndSettle();
    expect(find.text('Учёба'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('GitHub'), 160);
    expect(find.text('GitHub'), findsOneWidget);
  });

  testWidgets('empty home opens account editor and validates metadata', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: HomePage(repository: FakeGuestVault())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Общее'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    await tester.tap(find.byTooltip('Добавить аккаунт'));
    await tester.pumpAndSettle();
    expect(find.text('Добавление аккаунта'), findsOneWidget);
    await tester.ensureVisible(find.text('Сохранить аккаунт'));
    await tester.tap(find.text('Сохранить аккаунт'));
    await tester.pumpAndSettle();
    expect(find.text('Укажите название'), findsOneWidget);
    expect(find.text('Введите логин без пробелов'), findsOneWidget);
  });
}

FakeGuestVault _savedAccounts() => FakeGuestVault(
  const GuestVault(
    folders: ['Работа'],
    credentials: [
      GuestCredential(
        id: 'google',
        title: 'Google Workspace',
        url: 'https://workspace.google.com',
        login: 'test@example.org',
        password: 'test-only',
        folder: 'Работа',
      ),
      GuestCredential(
        id: 'github',
        title: 'GitHub',
        url: 'https://github.com',
        login: 'test',
        password: 'test-only',
        folder: 'Работа',
      ),
    ],
  ),
);
