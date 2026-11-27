import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'theme.dart';

/// Shipping shell. No links to prototype, billing or authentication screens.
class LocalAppShell extends StatelessWidget {
  const LocalAppShell({required this.child, this.footer, super.key});

  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF7FAFA),
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
            child: Row(
              children: [
                SvgPicture.asset('assets/logo.svg', width: 48, height: 48),
                const SizedBox(width: 14),
                const Text(
                  'КуарПасс',
                  style: TextStyle(
                    color: Palette.teal,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: child),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              child: footer,
            ),
        ],
      ),
    ),
  );
}
