import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../theme.dart';
import 'qr_session_link.dart';
import 'qr_transfer_page.dart';

class QrScanPage extends StatefulWidget {
  const QrScanPage({this.initiallySelected = const {}, super.key});

  final Set<String> initiallySelected;

  @override
  State<QrScanPage> createState() => _QrScanPageState();
}

class _QrScanPageState extends State<QrScanPage> {
  QrSessionLink? session;
  String? error;
  String? lastScanned;

  void _onDetect(BarcodeCapture capture) {
    if (!mounted || session != null) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.isEmpty || raw == lastScanned) continue;
      lastScanned = raw;
      try {
        final parsed = QrSessionLink.parse(raw);
        setState(() {
          session = parsed;
          error = null;
        });
      } on FormatException catch (exception) {
        setState(() => error = exception.message);
      }
      return;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Сканирование QR-кода')),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Expanded(
              child: session == null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: MobileScanner(
                        onDetect: _onDetect,
                        errorBuilder: (context, cameraError) => Center(
                          child: Text(
                            'Не удалось открыть камеру. Проверьте разрешение в настройках устройства.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Palette.error),
                          ),
                        ),
                      ),
                    )
                  : Center(
                      child: Icon(
                        Icons.qr_code_2,
                        size: 120,
                        color: Palette.teal,
                      ),
                    ),
            ),
            const SizedBox(height: 24),
            if (session case final scanned?) ...[
              const Text(
                'QR-код сессии распознан',
                style: TextStyle(
                  color: Palette.teal,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Сессия …${scanned.sessionId.substring(scanned.sessionId.length - 6)}',
              ),
              const SizedBox(height: 12),
              const Text(
                'Выберите локальные аккаунты и подтвердите передачу в браузер. Сейчас ничего не отправлено.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () =>
                    Navigator.of(context).pushReplacement<void, void>(
                      MaterialPageRoute<void>(
                        builder: (_) => QrTransferPage(
                          session: scanned,
                          initiallySelected: widget.initiallySelected,
                        ),
                      ),
                    ),
                child: const Text('Выбрать аккаунты'),
              ),
            ] else ...[
              Text(
                error ?? 'Наведите камеру на QR-код КуарПасс',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: error == null ? Palette.teal : Palette.error,
                ),
              ),
              if (error != null)
                TextButton(
                  onPressed: () => setState(() {
                    error = null;
                    lastScanned = null;
                  }),
                  child: const Text('Попробовать снова'),
                ),
            ],
          ],
        ),
      ),
    ),
  );
}
