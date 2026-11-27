import 'package:flutter/material.dart';

import '../theme.dart';
import 'account_picker.dart';
import 'preview_modal.dart';
import 'preview_models.dart';

class FolderDraft {
  const FolderDraft({
    required this.name,
    required this.icon,
    required this.accountIndexes,
  });

  final String name;
  final int icon;
  final Set<int> accountIndexes;
}

class FolderEditor extends StatefulWidget {
  const FolderEditor({required this.accounts, super.key});

  final List<PreviewAccount> accounts;

  @override
  State<FolderEditor> createState() => _FolderEditorState();
}

class _FolderEditorState extends State<FolderEditor> {
  static const icons = <IconData>[
    Icons.key,
    Icons.work_outline,
    Icons.school_outlined,
    Icons.home_outlined,
    Icons.business_center_outlined,
    Icons.payments_outlined,
    Icons.chat_bubble_outline,
  ];

  final name = TextEditingController();
  Set<int> selectedAccounts = {};
  int selectedIcon = 0;
  String? nameError;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> _chooseAccounts() async {
    final result = await showModalBottomSheet<Set<int>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFFF7FAFA),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => AccountPicker(
        accounts: widget.accounts,
        initiallySelected: selectedAccounts,
      ),
    );
    if (mounted && result != null) {
      setState(() => selectedAccounts = result);
    }
  }

  void _save() {
    final folderName = name.text.trim();
    setState(() {
      nameError = folderName.isEmpty ? 'Введите название папки' : null;
    });
    if (nameError != null) return;
    Navigator.of(context).pop(
      FolderDraft(
        name: folderName,
        icon: selectedIcon,
        accountIndexes: selectedAccounts,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PreviewModal(
    title: 'Добавление папки',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('СТИКЕР', style: _labelStyle),
        const SizedBox(height: 12),
        SizedBox(
          height: 50,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: icons.length,
            separatorBuilder: (_, _) => const SizedBox(width: 7),
            itemBuilder: (context, index) => Semantics(
              label: 'Стикер ${index + 1}',
              selected: selectedIcon == index,
              child: InkWell(
                onTap: () => setState(() => selectedIcon = index),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 50,
                  decoration: BoxDecoration(
                    color: selectedIcon == index
                        ? const Color(0xFFD9F3F3)
                        : const Color(0xFFF0F4F5),
                    borderRadius: BorderRadius.circular(12),
                    border: selectedIcon == index
                        ? Border.all(color: Palette.teal, width: 2)
                        : null,
                  ),
                  child: Icon(icons[index], color: Palette.teal),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 26),
        const Text('НАЗВАНИЕ ПАПКИ', style: _labelStyle),
        const SizedBox(height: 10),
        TextField(
          controller: name,
          maxLength: 40,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(
            hintText: 'Работа, учёба и т.д.',
            errorText: nameError,
            filled: true,
            fillColor: const Color(0xFFF0F4F5),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _chooseAccounts,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF659594),
          ),
          child: Text(
            selectedAccounts.isEmpty
                ? 'Добавить аккаунты'
                : 'Выбрано: ${selectedAccounts.length}',
          ),
        ),
        const SizedBox(height: 26),
        Center(
          child: FilledButton.icon(
            onPressed: _save,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFBDE4E4),
              foregroundColor: Palette.teal,
              minimumSize: const Size(235, 56),
            ),
            icon: const Icon(Icons.save),
            label: const Text('Сохранить папку'),
          ),
        ),
      ],
    ),
  );
}

const _labelStyle = TextStyle(
  color: Color(0xFF435252),
  fontWeight: FontWeight.w700,
  letterSpacing: 2,
  fontSize: 12,
);
