import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nordic_dfu/nordic_dfu.dart';

enum OtaStatus { idle, picking, scanning, uploading, verifying, success, error }

class OtaState {
  final OtaStatus status;
  final double progress;
  final String? filePath;
  final String? fileName;
  final String? dfuDeviceAddress;
  final String? deviceName;
  final String? errorMessage;
  final bool reconnected;

  const OtaState({
    this.status = OtaStatus.idle,
    this.progress = 0,
    this.filePath,
    this.fileName,
    this.dfuDeviceAddress,
    this.deviceName,
    this.errorMessage,
    this.reconnected = false,
  });

  OtaState copyWith({
    OtaStatus? status,
    double? progress,
    String? filePath,
    String? fileName,
    String? dfuDeviceAddress,
    String? deviceName,
    String? errorMessage,
    bool? reconnected,
    bool clearError = false,
  }) =>
      OtaState(
        status: status ?? this.status,
        progress: progress ?? this.progress,
        filePath: filePath ?? this.filePath,
        fileName: fileName ?? this.fileName,
        dfuDeviceAddress: dfuDeviceAddress ?? this.dfuDeviceAddress,
        deviceName: deviceName ?? this.deviceName,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
        reconnected: reconnected ?? this.reconnected,
      );
}

class OtaNotifier extends StateNotifier<OtaState> {
  OtaNotifier() : super(const OtaState());

  StreamSubscription<List<ScanResult>>? _scanSub;

  Future<void> pickFile() async {
    state = state.copyWith(status: OtaStatus.picking, clearError: true);

    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      allowMultiple: false,
    );

    if (result == null || result.files.isEmpty) {
      if (mounted) state = state.copyWith(status: OtaStatus.idle);
      return;
    }

    final file = result.files.first;
    if (mounted) {
      state = state.copyWith(
        status: OtaStatus.idle,
        filePath: file.path,
        fileName: file.name,
      );
    }
  }

  Future<void> scanForDfuDevice() async {
    if (state.status == OtaStatus.scanning) return;

    state = state.copyWith(
      status: OtaStatus.scanning,
      dfuDeviceAddress: null,
      clearError: true,
    );

    _scanSub?.cancel();
    _scanSub = FlutterBluePlus.onScanResults.listen((results) {
      if (!mounted) return;
      for (final r in results) {
        final name = r.advertisementData.advName;
        if (name.contains('DfuTarg') ||
            name.contains('DFU') ||
            name.contains('XIAO')) {
          _scanSub?.cancel();
          FlutterBluePlus.stopScan();
          state = state.copyWith(
            status: OtaStatus.idle,
            dfuDeviceAddress: r.device.remoteId.str,
            deviceName: name,
          );
          return;
        }
      }
    });

    await FlutterBluePlus.startScan(timeout: const Duration(seconds: 15));

    if (mounted && state.status == OtaStatus.scanning) {
      _scanSub?.cancel();
      state = state.copyWith(
        status: OtaStatus.error,
        errorMessage: 'DFUデバイスが見つかりません。BLE DFUキーを押してください。',
      );
    }
  }

  Future<void> startDfu() async {
    final path = state.filePath;
    final address = state.dfuDeviceAddress;
    if (path == null || address == null) return;

    state = state.copyWith(
      status: OtaStatus.uploading,
      progress: 0,
      clearError: true,
      reconnected: false,
    );

    try {
      await NordicDfu().startDfu(
        address,
        path,
        fileInAsset: false,
        dfuEventHandler: DfuEventHandler(
          onProgressChanged: (addr, percent, speed, avgSpeed, part, total) {
            if (mounted && state.status == OtaStatus.uploading) {
              state = state.copyWith(progress: percent / 100.0);
            }
          },
          onError: (addr, error, errorType, message) {
            if (mounted && state.status == OtaStatus.uploading) {
              state = state.copyWith(
                status: OtaStatus.error,
                errorMessage: 'DFU error: $message',
              );
            }
          },
          onDfuCompleted: (addr) {
            if (mounted) {
              _onTransferDone();
            }
          },
        ),
      );
      // Fallback: startDfu future resolved without onDfuCompleted
      if (mounted && state.status == OtaStatus.uploading) {
        _onTransferDone();
      }
    } catch (e) {
      if (mounted) {
        if (state.progress >= 0.95 || state.status == OtaStatus.verifying) {
          // Transfer was complete — BLE disconnect from reboot is expected
          if (state.status != OtaStatus.verifying) _onTransferDone();
        } else if (state.status == OtaStatus.uploading) {
          state = state.copyWith(
            status: OtaStatus.error,
            errorMessage: e.toString(),
          );
        }
      }
    }
  }

  void _onTransferDone() {
    state = state.copyWith(
      status: OtaStatus.verifying,
      progress: 1.0,
    );
    _waitForReboot();
  }

  Future<void> _waitForReboot() async {
    // Wait for device to reboot
    await Future.delayed(const Duration(seconds: 5));
    if (!mounted || state.status != OtaStatus.verifying) return;

    // Scan for the rebooted device (now running as normal keyboard)
    _scanSub?.cancel();
    bool found = false;

    _scanSub = FlutterBluePlus.onScanResults.listen((results) {
      if (!mounted || found) return;
      for (final r in results) {
        final name = r.advertisementData.advName;
        if (name.contains('SYNC24') || name.contains('sync24')) {
          found = true;
          _scanSub?.cancel();
          FlutterBluePlus.stopScan();
          _tryReconnect(r.device);
          return;
        }
      }
    });

    // Also check bonded devices (already paired = won't advertise)
    try {
      final bonded = await FlutterBluePlus.bondedDevices;
      for (final d in bonded) {
        if (d.platformName.contains('SYNC24') ||
            d.platformName.contains('sync24')) {
          if (!found) {
            found = true;
            _scanSub?.cancel();
            _tryReconnect(d);
            return;
          }
        }
      }
    } catch (_) {}

    await FlutterBluePlus.startScan(timeout: const Duration(seconds: 20));

    if (mounted && state.status == OtaStatus.verifying && !found) {
      _scanSub?.cancel();
      // Timeout — device not found, but transfer was complete
      state = state.copyWith(
        status: OtaStatus.success,
        reconnected: false,
      );
    }
  }

  Future<void> _tryReconnect(BluetoothDevice device) async {
    try {
      await device.connect(timeout: const Duration(seconds: 10));
      await device.disconnect();
      if (mounted) {
        state = state.copyWith(
          status: OtaStatus.success,
          reconnected: true,
        );
      }
    } catch (_) {
      // Connect failed but transfer was complete
      if (mounted) {
        state = state.copyWith(
          status: OtaStatus.success,
          reconnected: false,
        );
      }
    }
  }

  void reset() {
    _scanSub?.cancel();
    state = const OtaState();
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    super.dispose();
  }
}

final otaProvider = StateNotifierProvider<OtaNotifier, OtaState>(
  (ref) => OtaNotifier(),
);

class OtaScreen extends ConsumerWidget {
  const OtaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ota = ref.watch(otaProvider);
    final theme = Theme.of(context);
    final isBusy =
        ota.status == OtaStatus.uploading || ota.status == OtaStatus.verifying;

    return Scaffold(
      appBar: AppBar(title: const Text('ファームウェア更新')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStep(
              theme,
              step: 1,
              title: 'ファームウェアを選択',
              subtitle: ota.fileName,
              trailing: FilledButton.tonal(
                onPressed: isBusy
                    ? null
                    : () => ref.read(otaProvider.notifier).pickFile(),
                child: Text(ota.filePath == null ? '選択' : '変更'),
              ),
              done: ota.filePath != null,
            ),
            const SizedBox(height: 16),
            _buildStep(
              theme,
              step: 2,
              title: 'BLE DFUキーを押す',
              subtitle: ota.dfuDeviceAddress != null
                  ? 'DFUデバイス: ${ota.dfuDeviceAddress}'
                  : 'SYNC24のBLE DFUキーを押してください',
              trailing: FilledButton.tonal(
                onPressed: ota.filePath == null ||
                        isBusy ||
                        ota.status == OtaStatus.scanning
                    ? null
                    : () => ref.read(otaProvider.notifier).scanForDfuDevice(),
                child: ota.status == OtaStatus.scanning
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('検出'),
              ),
              done: ota.dfuDeviceAddress != null,
            ),
            const SizedBox(height: 16),
            _buildStep(
              theme,
              step: 3,
              title: '更新を実行',
              subtitle: _step3Subtitle(ota),
              trailing: FilledButton(
                onPressed: ota.filePath != null &&
                        ota.dfuDeviceAddress != null &&
                        !isBusy &&
                        ota.status != OtaStatus.success
                    ? () => ref.read(otaProvider.notifier).startDfu()
                    : null,
                child: const Text('更新開始'),
              ),
              done: ota.status == OtaStatus.success,
            ),
            if (ota.status == OtaStatus.uploading) ...[
              const SizedBox(height: 24),
              LinearProgressIndicator(value: ota.progress),
              const SizedBox(height: 8),
              Text(
                '${(ota.progress * 100).toInt()}% — 転送中は電源を切らないでください',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
            if (ota.status == OtaStatus.verifying) ...[
              const SizedBox(height: 24),
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Text(
                'デバイスの再起動を待っています...',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
            if (ota.status == OtaStatus.success) ...[
              const SizedBox(height: 24),
              Card(
                color: theme.colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle,
                          color: theme.colorScheme.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          ota.reconnected
                              ? 'ファームウェア更新完了。\nデバイスの再起動を確認しました。'
                              : 'ファームウェア転送完了。\nデバイスに手動で再接続してください。',
                          style: TextStyle(
                              color: theme.colorScheme.onPrimaryContainer),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => ref.read(otaProvider.notifier).reset(),
                child: const Text('別のファームウェアを更新'),
              ),
            ],
            if (ota.errorMessage != null &&
                ota.status != OtaStatus.success) ...[
              const SizedBox(height: 16),
              Card(
                color: theme.colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: theme.colorScheme.error),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ota.errorMessage!,
                          style: TextStyle(
                              color: theme.colorScheme.onErrorContainer),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String? _step3Subtitle(OtaState ota) {
    switch (ota.status) {
      case OtaStatus.uploading:
        return '${(ota.progress * 100).toInt()}%';
      case OtaStatus.verifying:
        return 'デバイス再起動確認中...';
      case OtaStatus.success:
        return ota.reconnected ? '更新完了（確認済み）' : '転送完了';
      default:
        return null;
    }
  }

  Widget _buildStep(
    ThemeData theme, {
    required int step,
    required String title,
    String? subtitle,
    Widget? trailing,
    bool done = false,
  }) {
    return Row(
      children: [
        CircleAvatar(
          radius: 16,
          backgroundColor: done
              ? theme.colorScheme.primary
              : theme.colorScheme.surfaceContainerHighest,
          child: done
              ? Icon(Icons.check, size: 18, color: theme.colorScheme.onPrimary)
              : Text('$step',
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleSmall),
              if (subtitle != null)
                Text(subtitle,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.outline)),
            ],
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }
}
