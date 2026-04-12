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
  final String? firmwareVersion;

  const OtaState({
    this.status = OtaStatus.idle,
    this.progress = 0,
    this.filePath,
    this.fileName,
    this.dfuDeviceAddress,
    this.deviceName,
    this.errorMessage,
    this.reconnected = false,
    this.firmwareVersion,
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
    String? firmwareVersion,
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
        firmwareVersion: firmwareVersion ?? this.firmwareVersion,
      );
}

class OtaNotifier extends StateNotifier<OtaState> {
  OtaNotifier() : super(const OtaState());

  StreamSubscription<List<ScanResult>>? _scanSub;
  Timer? _watchdog;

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
        // Adafruit bootloader advertises as "AdaDFU", Nordic as "DfuTarg",
        // XIAO bootloader uses board name. 'DFU' catches AdaDFU too.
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
              // Device reboots after 100% — trigger done immediately
              if (percent >= 100) {
                _watchdog?.cancel();
                _onTransferDone();
                return;
              }
              // Watchdog: if progress > 90% and stalls for 10s, assume done
              if (percent > 90) _resetWatchdog();
            }
          },
          onError: (addr, error, errorType, message) {
            _watchdog?.cancel();
            if (mounted && state.status == OtaStatus.uploading) {
              // If near-complete, treat BLE disconnect errors as success
              if (state.progress >= 0.90) {
                _onTransferDone();
              } else {
                state = state.copyWith(
                  status: OtaStatus.error,
                  errorMessage: '転送エラー: $message',
                );
              }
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
      _watchdog?.cancel();
      if (mounted) {
        if (state.progress >= 0.90 || state.status == OtaStatus.verifying) {
          // Transfer was near-complete — BLE disconnect from reboot is expected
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

  void _resetWatchdog() {
    _watchdog?.cancel();
    _watchdog = Timer(const Duration(seconds: 10), () {
      if (mounted && state.status == OtaStatus.uploading) {
        _onTransferDone();
      }
    });
  }

  void _onTransferDone() {
    if (state.status == OtaStatus.verifying ||
        state.status == OtaStatus.success) return;
    _watchdog?.cancel();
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
      final version = await _readFirmwareVersion(device);
      await device.disconnect();
      if (mounted) {
        state = state.copyWith(
          status: OtaStatus.success,
          reconnected: true,
          firmwareVersion: version,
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

  /// Connect to a user-selected device, read firmware version, disconnect.
  Future<void> verifyDevice(BluetoothDevice device) async {
    try {
      await device.connect(timeout: const Duration(seconds: 10));
      final version = await _readFirmwareVersion(device);
      await device.disconnect();
      if (mounted) {
        state = state.copyWith(
          reconnected: true,
          firmwareVersion: version,
        );
      }
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          errorMessage: '接続失敗: $e',
        );
      }
    }
  }

  /// Read DIS Firmware Revision String (0x180A / 0x2A26).
  Future<String?> _readFirmwareVersion(BluetoothDevice device) async {
    try {
      final services = await device.discoverServices();
      for (final s in services) {
        // Device Information Service
        if (s.uuid == Guid('180a')) {
          for (final c in s.characteristics) {
            // Firmware Revision String
            if (c.uuid == Guid('2a26')) {
              final val = await c.read();
              if (val.isNotEmpty) return String.fromCharCodes(val);
            }
          }
          // Fallback: Software Revision String
          for (final c in s.characteristics) {
            if (c.uuid == Guid('2a28')) {
              final val = await c.read();
              if (val.isNotEmpty) return String.fromCharCodes(val);
            }
          }
        }
      }
    } catch (_) {}
    return null;
  }

  void reset() {
    _scanSub?.cancel();
    _watchdog?.cancel();
    state = const OtaState();
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    _watchdog?.cancel();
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
                ota.progress >= 1.0
                    ? '転送完了 — デバイスが再起動します...'
                    : '${(ota.progress * 100).toInt()}% 転送中 — デバイスの電源を切らないでください',
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
            if (ota.status == OtaStatus.verifying) ...[
              const SizedBox(height: 24),
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Text(
                'デバイスが再起動中です。再接続を確認しています...',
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.check_circle,
                              color: theme.colorScheme.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              ota.reconnected
                                  ? 'ファームウェア更新が完了しました！'
                                  : 'ファームウェア転送が完了しました。',
                              style: TextStyle(
                                  color: theme.colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      if (ota.firmwareVersion != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'ファームウェアバージョン: ${ota.firmwareVersion}',
                          style: TextStyle(
                              color: theme.colorScheme.onPrimaryContainer),
                        ),
                      ],
                      if (!ota.reconnected) ...[
                        const SizedBox(height: 8),
                        Text(
                          'デバイスが自動検出できませんでした。',
                          style: TextStyle(
                              color: theme.colorScheme.onPrimaryContainer),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (!ota.reconnected || ota.firmwareVersion == null)
                FilledButton.tonal(
                  onPressed: () => _showDevicePicker(context, ref),
                  child: const Text('手動でデバイスを確認'),
                ),
              const SizedBox(height: 8),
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

  void _showDevicePicker(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => _DevicePickerSheet(
        onDeviceSelected: (device) {
          Navigator.pop(ctx);
          ref.read(otaProvider.notifier).verifyDevice(device);
        },
      ),
    );
  }

  String? _step3Subtitle(OtaState ota) {
    switch (ota.status) {
      case OtaStatus.uploading:
        if (ota.progress >= 1.0) return '転送完了 — 再起動待ち';
        return '${(ota.progress * 100).toInt()}% 転送中';
      case OtaStatus.verifying:
        return 'デバイス再起動中 — 再接続確認しています...';
      case OtaStatus.success:
        return ota.reconnected ? '更新完了（再起動確認済み）' : '転送完了（手動再接続が必要）';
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

class _DevicePickerSheet extends StatefulWidget {
  final void Function(BluetoothDevice) onDeviceSelected;
  const _DevicePickerSheet({required this.onDeviceSelected});

  @override
  State<_DevicePickerSheet> createState() => _DevicePickerSheetState();
}

class _DevicePickerSheetState extends State<_DevicePickerSheet> {
  List<BluetoothDevice> _bonded = [];
  List<ScanResult> _scanResults = [];
  bool _scanning = false;
  StreamSubscription<List<ScanResult>>? _scanSub;

  @override
  void initState() {
    super.initState();
    _loadBondedAndScan();
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    FlutterBluePlus.stopScan();
    super.dispose();
  }

  Future<void> _loadBondedAndScan() async {
    try {
      final bonded = await FlutterBluePlus.bondedDevices;
      final system = await FlutterBluePlus.systemDevices([]);
      final ids = bonded.map((d) => d.remoteId).toSet();
      for (final d in system) {
        if (!ids.contains(d.remoteId)) bonded.add(d);
      }
      if (mounted) setState(() => _bonded = bonded);
    } catch (_) {}

    setState(() => _scanning = true);
    _scanSub = FlutterBluePlus.onScanResults.listen((results) {
      if (mounted) {
        setState(() {
          _scanResults = results
              .where((r) => r.advertisementData.advName.isNotEmpty)
              .toList();
        });
      }
    });
    await FlutterBluePlus.startScan(timeout: const Duration(seconds: 10));
    if (mounted) setState(() => _scanning = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      initialChildSize: 0.5,
      minChildSize: 0.3,
      maxChildSize: 0.8,
      expand: false,
      builder: (context, scrollController) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('デバイスを選択', style: theme.textTheme.titleMedium),
                const Spacer(),
                if (_scanning)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                controller: scrollController,
                children: [
                  if (_bonded.isNotEmpty) ...[
                    Text('ペアリング済み',
                        style: theme.textTheme.labelSmall
                            ?.copyWith(color: theme.colorScheme.outline)),
                    ..._bonded.map((d) => ListTile(
                          dense: true,
                          leading:
                              const Icon(Icons.bluetooth_connected, size: 20),
                          title: Text(d.platformName.isNotEmpty
                              ? d.platformName
                              : d.remoteId.str),
                          subtitle: Text(d.remoteId.str,
                              style: theme.textTheme.bodySmall),
                          onTap: () => widget.onDeviceSelected(d),
                        )),
                    const Divider(),
                  ],
                  if (_scanResults.isNotEmpty) ...[
                    Text('スキャン結果',
                        style: theme.textTheme.labelSmall
                            ?.copyWith(color: theme.colorScheme.outline)),
                    ..._scanResults.map((r) => ListTile(
                          dense: true,
                          leading: const Icon(Icons.bluetooth, size: 20),
                          title: Text(r.advertisementData.advName),
                          subtitle: Text(
                              '${r.device.remoteId.str}  RSSI: ${r.rssi}',
                              style: theme.textTheme.bodySmall),
                          onTap: () => widget.onDeviceSelected(r.device),
                        )),
                  ],
                  if (_bonded.isEmpty && _scanResults.isEmpty && !_scanning)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: Text('デバイスが見つかりません')),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
