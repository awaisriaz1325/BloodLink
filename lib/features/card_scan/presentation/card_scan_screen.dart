import 'dart:async';
import 'dart:io';

import 'package:bloodlink/features/card_scan/data/mlkit_text_reader.dart';
import 'package:bloodlink/features/card_scan/domain/blood_group_parser.dart';
import 'package:bloodlink/features/card_scan/domain/text_reader.dart';
import 'package:bloodlink/features/location/presentation/location_providers.dart';
import 'package:bloodlink/features/profile/domain/blood_group.dart';
import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final textReaderProvider = Provider<TextReader>(
  (ref) => const MlKitTextReader(),
);

/// Opens the scanner and returns the blood group it read, or null.
/// Tests override this to skip the camera.
final cardScanLauncherProvider =
    Provider<Future<BloodGroup?> Function(BuildContext)>(
      (ref) =>
          (context) => Navigator.of(context).push<BloodGroup>(
            MaterialPageRoute(builder: (_) => const CardScanScreen()),
          ),
    );

/// Live camera preview; a photo is read on the phone and then deleted.
class CardScanScreen extends ConsumerStatefulWidget {
  const CardScanScreen({super.key});

  @override
  ConsumerState<CardScanScreen> createState() => _CardScanScreenState();
}

class _CardScanScreenState extends ConsumerState<CardScanScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _denied = false;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _message = 'No camera found on this phone.');
        return;
      }
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        back,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _denied = false;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _denied = e.code.contains('AccessDenied');
        _message = _denied ? null : 'The camera could not start.';
      });
    }
  }

  // Release the camera while the app is in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (state == AppLifecycleState.inactive && controller != null) {
      _controller = null;
      unawaited(controller.dispose());
    } else if (state == AppLifecycleState.resumed && _controller == null) {
      unawaited(_start());
    }
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    String? path;
    try {
      final photo = await controller.takePicture();
      path = photo.path;
      final text = await ref.read(textReaderProvider).readText(path);
      final group = parseBloodGroup(text);
      if (!mounted) return;
      if (group != null) {
        Navigator.of(context).pop(group);
        return;
      }
      setState(
        () => _message =
            "Couldn't find a blood group. Hold the card flat and closer, in "
            'good light, and try again.',
      );
    } on Object {
      if (mounted) {
        setState(() => _message = 'That did not work. Try again.');
      }
    } finally {
      if (path != null) {
        try {
          await File(path).delete();
        } on FileSystemException {
          // Already gone.
        }
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controller = _controller;
    return Scaffold(
      appBar: AppBar(title: const Text('Scan donor card')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Center(
                  child: _denied
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.no_photography, size: 48),
                            const SizedBox(height: 8),
                            const Text('Camera access is off'),
                            const SizedBox(height: 8),
                            FilledButton(
                              onPressed: () => ref
                                  .read(locationServiceProvider)
                                  .openAppSettings(),
                              child: const Text('Open settings'),
                            ),
                          ],
                        )
                      : controller == null
                      ? const CircularProgressIndicator()
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: CameraPreview(controller),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              if (_message case final message?)
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              const SizedBox(height: 8),
              Text(
                'Fit the card in the frame. The photo is read on this phone '
                'and deleted straight after.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: controller == null || _busy ? null : _capture,
                icon: _busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.camera_alt),
                label: const Text('Take photo'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
