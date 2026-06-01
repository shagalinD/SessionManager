import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:session_manager/session_manager_app.dart';

import 'core/crypto/encryption_service.dart';
import 'core/network/device_address.dart';
import 'features/credentials/data/credentials_repository_impl.dart';
import 'features/credentials/domain/credentials_repository.dart';
import 'features/credentials/presentation/credentials_notifier.dart';
import 'features/server/local_http_server.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final encryption = EncryptionService();
  await encryption.init();

  final CredentialsRepository repository = CredentialsRepositoryImpl(
    encryption: encryption,
  );

  final server = LocalHttpServer(repository);
  await server.start();

  final deviceAddress = DeviceAddressService();
  runApp(
    MultiProvider(
      providers: [
        Provider<EncryptionService>.value(value: encryption),
        Provider<CredentialsRepository>.value(value: repository),
        Provider<LocalHttpServer>.value(value: server),
        Provider<DeviceAddressService>.value(value: deviceAddress),
        ChangeNotifierProvider(
          create: (_) => CredentialsNotifier(repository)..load(),
        ),
        ChangeNotifierProvider(create: (_) => SessionFlowNotifier()),
      ],
      child: const SessionManagerApp(),
    ),
  );
}
