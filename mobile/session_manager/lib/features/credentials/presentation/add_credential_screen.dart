import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/service_catalog.dart';
import '../domain/credentials_repository.dart';
import 'credentials_notifier.dart';

class AddCredentialScreen extends StatefulWidget {
  const AddCredentialScreen({super.key});

  @override
  State<AddCredentialScreen> createState() => _AddCredentialScreenState();
}

class _AddCredentialScreenState extends State<AddCredentialScreen> {
  final _formKey = GlobalKey<FormState>();
  final _serviceController = TextEditingController();
  final _loginController = TextEditingController();
  final _passwordController = TextEditingController();
  ServiceEntry? _selectedService;
  bool _saving = false;

  @override
  void dispose() {
    _serviceController.dispose();
    _loginController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final repo = context.read<CredentialsRepository>();
      final service = _selectedService;
      if (service == null) {
        throw StateError('Выберите сервис из списка подсказок.');
      }
      await repo.upsert(
        url: service.url,
        serviceName: service.name,
        login: _loginController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;
      await context.read<CredentialsNotifier>().load();
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Добавить запись')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Выберите сервис из подсказок, заполните логин и пароль. После сохранения запись появится в общем списке.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              Autocomplete<ServiceEntry>(
                displayStringForOption: (option) => option.name,
                optionsBuilder: (value) => searchServices(value.text),
                onSelected: (option) {
                  _selectedService = option;
                  _serviceController.text = option.name;
                },
                fieldViewBuilder:
                    (context, textController, focusNode, onFieldSubmitted) {
                      if (_serviceController.text.isNotEmpty &&
                          textController.text != _serviceController.text) {
                        textController.text = _serviceController.text;
                      }
                      return TextFormField(
                        controller: textController,
                        focusNode: focusNode,
                        decoration: const InputDecoration(
                          labelText: 'Сервис',
                          hintText: 'GitHub, Figma, Notion...',
                        ),
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        onChanged: (_) => _selectedService = null,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Укажите название сервиса';
                          }
                          if (_selectedService == null) {
                            return 'Выберите сервис из списка';
                          }
                          return null;
                        },
                      );
                    },
                optionsViewBuilder: (context, onSelected, options) {
                  return Align(
                    alignment: Alignment.topLeft,
                    child: Material(
                      elevation: 4,
                      borderRadius: BorderRadius.circular(16),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 280),
                        child: ListView.builder(
                          padding: EdgeInsets.zero,
                          shrinkWrap: true,
                          itemCount: options.length,
                          itemBuilder: (context, index) {
                            final option = options.elementAt(index);
                            return ListTile(
                              title: Text(option.name),
                              subtitle: Text(option.url),
                              onTap: () => onSelected(option),
                            );
                          },
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _loginController,
                decoration: const InputDecoration(labelText: 'Логин'),
                autocorrect: false,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Укажите логин';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passwordController,
                decoration: const InputDecoration(labelText: 'Пароль'),
                obscureText: true,
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Укажите пароль';
                  return null;
                },
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Сохранить', style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
