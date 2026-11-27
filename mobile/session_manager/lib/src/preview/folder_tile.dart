import 'package:flutter/material.dart';

import '../theme.dart';
import 'preview_models.dart';

class FolderTile extends StatelessWidget {
  const FolderTile({
    super.key,
    required this.folder,
    required this.selected,
    required this.count,
    required this.onTap,
  });

  final PreviewFolder folder;
  final bool selected;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? Colors.white : const Color(0xFFE5ECEE),
    borderRadius: BorderRadius.circular(24),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        height: 76,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          border: selected
              ? Border.all(color: const Color(0xFFD0EEEE), width: 2)
              : null,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Icon(
              _icon,
              color: selected ? Palette.teal : Palette.muted,
              size: 28,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                folder.name,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? const Color(0xFFD9F3F3) : Colors.transparent,
                shape: BoxShape.circle,
              ),
              child: Text('$count', style: const TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
    ),
  );

  IconData get _icon => switch (folder.icon) {
    0 => Icons.key,
    1 => Icons.work_outline,
    2 => Icons.school_outlined,
    3 => Icons.home_outlined,
    4 => Icons.business_center_outlined,
    5 => Icons.payments_outlined,
    6 => Icons.chat_bubble_outline,
    _ => Icons.folder_outlined,
  };
}
