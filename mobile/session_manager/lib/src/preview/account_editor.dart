import 'package:flutter/material.dart';

import '../theme.dart';
import '../guest/guest_vault_repository.dart';
import 'preview_models.dart';
import 'preview_modal.dart';

class AccountEditor extends StatefulWidget {
  const AccountEditor({required this.folder, this.account, super.key});

  final String folder;
  final PreviewAccount? account;

  @override
  State<AccountEditor> createState() => _AccountEditorState();
}

class _AccountEditorState extends State<AccountEditor> {
  late final TextEditingController title;
  late final TextEditingController url;
  late final TextEditingController login;
  late final TextEditingController notes;
  final password = TextEditingController();
  bool hidePassword = true;
  String? titleError;
  String? urlError;
  String? loginError;
  String? passwordError;

  @override
  void initState() {
    super.initState();
    title = TextEditingController(text: widget.account?.title);
    url = TextEditingController(text: widget.account?.url);
    login = TextEditingController(text: widget.account?.login);
    notes = TextEditingController(text: widget.account?.notes);
    password.text = widget.account?.password ?? '';
  }

  @override
  void dispose() {
    title.dispose();
    url.dispose();
    login.dispose();
    notes.dispose();
    password.dispose();
    super.dispose();
  }

  void _submit() {
    final parsedUrl = Uri.tryParse(url.text.trim());
    setState(() {
      titleError = title.text.trim().isEmpty ? 'Укажите название' : null;
      urlError =
          parsedUrl == null ||
              parsedUrl.scheme != 'https' ||
              parsedUrl.host.isEmpty ||
              parsedUrl.userInfo.isNotEmpty
          ? 'Введите адрес сайта вида https://example.com'
          : null;
      loginError =
          login.text.trim().isEmpty || login.text.contains(RegExp(r'\s'))
          ? 'Введите логин без пробелов'
          : null;
      passwordError = password.text.isEmpty ? 'Введите пароль' : null;
    });
    if (titleError != null ||
        urlError != null ||
        loginError != null ||
        passwordError != null) {
      return;
    }
    Navigator.of(context).pop(
      PreviewAccount(
        id: widget.account?.id ?? newGuestCredentialId(),
        password: password.text,
        title: title.text.trim(),
        url: url.text.trim(),
        login: login.text.trim(),
        notes: notes.text.trim(),
        folder: widget.folder,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PreviewModal(
    title: widget.account == null
        ? 'Добавление аккаунта'
        : 'Изменение аккаунта',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Аккаунт сохраняется в защищённом хранилище этого устройства. QR-передача требует отдельного подтверждения.',
          style: TextStyle(color: Palette.muted, fontSize: 12),
        ),
        const SizedBox(height: 22),
        _EditorField(
          label: 'НАЗВАНИЕ',
          controller: title,
          hint: 'GitHub, Figma и т.д.',
          icon: Icons.apps,
          error: titleError,
        ),
        const SizedBox(height: 20),
        _EditorField(
          label: 'АДРЕС САЙТА',
          controller: url,
          hint: 'https://www.example.com',
          icon: Icons.language,
          keyboardType: TextInputType.url,
          error: urlError,
        ),
        const SizedBox(height: 20),
        _EditorField(
          label: 'ЛОГИН',
          controller: login,
          hint: 'Логин или почта',
          icon: Icons.person_outline,
          error: loginError,
        ),
        const SizedBox(height: 20),
        _EditorField(
          label: widget.account == null ? 'ПАРОЛЬ' : 'НОВЫЙ ПАРОЛЬ',
          controller: password,
          hint: 'Пароль аккаунта',
          error: passwordError,
          sensitive: true,
          keyboardType: TextInputType.visiblePassword,
          icon: hidePassword
              ? Icons.visibility_outlined
              : Icons.visibility_off_outlined,
          obscure: hidePassword,
          onIconPressed: () => setState(() => hidePassword = !hidePassword),
        ),
        const SizedBox(height: 20),
        _EditorField(
          label: 'ЗАМЕТКИ',
          controller: notes,
          hint: 'Дополнительные сведения',
          maxLines: 3,
        ),
        const SizedBox(height: 30),
        FilledButton.icon(
          onPressed: _submit,
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFBDE4E4),
            foregroundColor: Palette.teal,
            minimumSize: const Size.fromHeight(54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          icon: const Icon(Icons.save),
          label: Text(
            widget.account == null
                ? 'Сохранить аккаунт'
                : 'Сохранить изменения',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class _EditorField extends StatelessWidget {
  const _EditorField({
    required this.label,
    required this.controller,
    required this.hint,
    this.icon,
    this.onIconPressed,
    this.error,
    this.keyboardType,
    this.maxLines = 1,
    this.obscure = false,
    this.sensitive = false,
  });

  final String label;
  final TextEditingController controller;
  final String hint;
  final IconData? icon;
  final VoidCallback? onIconPressed;
  final String? error;
  final TextInputType? keyboardType;
  final int maxLines;
  final bool obscure;
  final bool sensitive;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          color: Color(0xFF435252),
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 2,
        ),
      ),
      const SizedBox(height: 9),
      TextField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        obscureText: obscure,
        enableSuggestions: !sensitive,
        autocorrect: !sensitive,
        enableIMEPersonalizedLearning: !sensitive,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Color(0xFFB1BCBA)),
          errorText: error,
          filled: true,
          fillColor: const Color(0xFFF0F4F5),
          suffixIcon: icon == null
              ? null
              : IconButton(
                  onPressed: onIconPressed,
                  tooltip: onIconPressed == null
                      ? null
                      : obscure
                      ? 'Показать пароль'
                      : 'Скрыть пароль',
                  icon: Icon(icon, color: const Color(0xFFAAB8B6)),
                ),
          border: OutlineInputBorder(
            borderSide: BorderSide.none,
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    ],
  );
}
