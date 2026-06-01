import 'package:flutter/material.dart';
import 'package:session_manager/core/theme/app_theme.dart';
import 'package:session_manager/features/credentials/presentation/credentials_list_screen.dart';

class SessionManagerApp extends StatelessWidget {
  const SessionManagerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Session Manager',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: const CredentialsListScreen(),
    );
  }
}
