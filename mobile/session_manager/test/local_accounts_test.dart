import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kuarpass/src/guest/guest_vault_repository.dart';
import 'package:kuarpass/src/preview/home_page.dart';

import 'fake_guest_vault.dart';

void main() {
  testWidgets('local account password persists and survives reopening home', (
    tester,
  ) async {
    final repository = FakeGuestVault();
    await tester.pumpWidget(
      MaterialApp(home: HomePage(repository: repository)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Добавить аккаунт'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'My account');
    await tester.enterText(fields.at(1), 'https://example.org');
    await tester.enterText(fields.at(2), 'person@example.org');
    await tester.ensureVisible(fields.at(3));
    await tester.enterText(fields.at(3), 'local-password');
    await tester.ensureVisible(find.text('Сохранить аккаунт'));
    await tester.tap(find.text('Сохранить аккаунт'));
    await tester.pumpAndSettle();
    expect(repository.saves, 1);
    expect(repository.vault.credentials.single.password, 'local-password');
    final id = repository.vault.credentials.single.id;
    expect(id, isNotEmpty);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(home: HomePage(repository: repository)),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('My account'), 120);
    expect(find.text('My account'), findsOneWidget);
    expect(find.text('local-password'), findsNothing);
    expect(repository.vault.credentials.single.id, id);

    repository.failSave = true;
    await tester.drag(find.byType(ListView).first, const Offset(0, -160));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Изменить'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'New title');
    await tester.ensureVisible(find.text('Сохранить изменения'));
    await tester.tap(find.text('Сохранить изменения'));
    await tester.pumpAndSettle();
    expect(repository.vault.credentials.single.title, 'My account');
    expect(repository.vault.credentials.single.password, 'local-password');
    expect(find.text('My account'), findsOneWidget);

    repository.failSave = false;
    await tester.drag(find.byType(ListView).first, const Offset(0, -160));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Изменить'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'New title');
    await tester.ensureVisible(find.text('Сохранить изменения'));
    await tester.tap(find.text('Сохранить изменения'));
    await tester.pumpAndSettle();
    expect(repository.vault.credentials.single.title, 'New title');
    expect(repository.vault.credentials.single.id, id);
    expect(repository.vault.credentials.single.password, 'local-password');
  });

  testWidgets('failed vault read never allows overwriting it', (tester) async {
    final repository = FakeGuestVault()..failLoad = true;
    await tester.pumpWidget(
      MaterialApp(home: HomePage(repository: repository)),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Изменение данных заблокировано'),
      findsOneWidget,
    );
    expect(find.byTooltip('Добавить аккаунт'), findsNothing);
    expect(repository.saves, 0);
    repository.failLoad = false;
    await tester.tap(find.text('Открыть снова'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Добавить аккаунт'), findsOneWidget);
  });

  test('legacy vault remains readable; folder icons survive encoding', () {
    final legacy = GuestVault.decode(
      '{"version":1,"folders":["Общее"],"credentials":[]}',
    );
    expect(legacy.folderIcons, isEmpty);
    final vault = GuestVault.decode(
      const GuestVault(
        folders: ['Учёба'],
        credentials: [],
        folderIcons: {'Учёба': 2},
      ).encode(),
    );
    expect(vault.folderIcons['Учёба'], 2);
  });
}
