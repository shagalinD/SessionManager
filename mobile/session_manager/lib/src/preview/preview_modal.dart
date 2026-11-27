import 'package:flutter/material.dart';

import '../theme.dart';

class PreviewModal extends StatelessWidget {
  const PreviewModal({required this.title, required this.child, super.key});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: const Color(0xFFF7FAFA),
    insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    clipBehavior: Clip.antiAlias,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 470),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 70,
            color: const Color(0xFFD0EDEE),
            padding: const EdgeInsets.only(left: 28, right: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Palette.teal,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Закрыть',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: Palette.teal),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: child,
            ),
          ),
        ],
      ),
    ),
  );
}
