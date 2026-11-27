import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'theme.dart';

/// Local startup screen; it does not connect to the backend or require login.
class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Palette.teal,
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(36, 24, 36, 38),
        child: Column(
          children: [
            const Spacer(),
            SvgPicture.asset('assets/logo.svg', width: 160, height: 160),
            const SizedBox(height: 12),
            const Text(
              'КуарПасс',
              style: TextStyle(
                color: Colors.white,
                fontSize: 29,
                fontWeight: FontWeight.w800,
                letterSpacing: 2,
              ),
            ),
            const Spacer(),
            const LinearProgressIndicator(
              color: Colors.white,
              backgroundColor: Color(0x66FFFFFF),
            ),
            const SizedBox(height: 18),
            const Text(
              'Открываем локальное хранилище…',
              style: TextStyle(color: Colors.white70),
            ),
          ],
        ),
      ),
    ),
  );
}
