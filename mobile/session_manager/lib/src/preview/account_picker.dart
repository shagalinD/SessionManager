import 'package:flutter/material.dart';

import '../theme.dart';
import 'preview_models.dart';

class AccountPicker extends StatefulWidget {
  const AccountPicker({
    required this.accounts,
    required this.initiallySelected,
    super.key,
  });

  final List<PreviewAccount> accounts;
  final Set<int> initiallySelected;

  @override
  State<AccountPicker> createState() => _AccountPickerState();
}

class _AccountPickerState extends State<AccountPicker> {
  final search = TextEditingController();
  late final Set<int> selected = {...widget.initiallySelected};

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    heightFactor: 0.88,
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        14,
        24,
        MediaQuery.viewInsetsOf(context).bottom + 18,
      ),
      child: Column(
        children: [
          Container(
            width: 45,
            height: 5,
            decoration: BoxDecoration(
              color: Palette.hint,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Выберите аккаунты',
            style: TextStyle(
              color: Palette.teal,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Поиск...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: widget.accounts.isEmpty
                ? const Center(child: Text('Пока нет аккаунтов для добавления'))
                : ListView.builder(
                    itemCount: widget.accounts.length,
                    itemBuilder: (context, index) {
                      final account = widget.accounts[index];
                      final query = search.text.trim().toLowerCase();
                      if (query.isNotEmpty &&
                          !account.title.toLowerCase().contains(query) &&
                          !account.login.toLowerCase().contains(query)) {
                        return const SizedBox.shrink();
                      }
                      final isSelected = selected.contains(index);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          child: CheckboxListTile(
                            value: isSelected,
                            onChanged: (_) => setState(() {
                              if (isSelected) {
                                selected.remove(index);
                              } else {
                                selected.add(index);
                              }
                            }),
                            title: Text(account.title),
                            subtitle: Text(account.login),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(selected),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              backgroundColor: Palette.teal,
            ),
            child: Text('Добавить аккаунты (${selected.length})'),
          ),
        ],
      ),
    ),
  );
}
