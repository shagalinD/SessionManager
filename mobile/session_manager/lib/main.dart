import 'package:flutter/material.dart';

import 'src/guest/guest_vault_repository.dart';
import 'src/preview/home_page.dart';
import 'src/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KuarPassApp());
}

/// The only shipping entry point: local accounts and QR transfer, no sign-in.
class KuarPassApp extends StatelessWidget {
  const KuarPassApp({this.repository, super.key});

  final GuestVaultRepository? repository;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'КуарПасс',
    theme: appTheme,
    home: HomePage(repository: repository),
    debugShowCheckedModeBanner: false,
  );
}
