import 'package:flutter/material.dart';

import '../theme.dart';
import 'preview_models.dart';

class AccountTile extends StatelessWidget {
  const AccountTile({
    super.key,
    required this.account,
    required this.selecting,
    required this.selected,
    required this.onSelect,
    required this.onEdit,
    required this.onDelete,
  });

  final PreviewAccount account;
  final bool selecting;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(25),
      boxShadow: const [BoxShadow(color: Color(0x10002222), blurRadius: 16)],
    ),
    clipBehavior: Clip.antiAlias,
    child: Row(
      children: [
        Container(width: 10, height: 118, color: const Color(0xFFD4EEEE)),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  account.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  account.login,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, color: Palette.muted),
                ),
              ],
            ),
          ),
        ),
        if (selecting)
          Checkbox(value: selected, onChanged: (_) => onSelect())
        else
          Column(
            children: [
              IconButton(
                tooltip: 'Изменить',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, color: Palette.muted),
              ),
              IconButton(
                tooltip: 'Удалить',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline, color: Palette.muted),
              ),
            ],
          ),
        const SizedBox(width: 8),
      ],
    ),
  );
}
