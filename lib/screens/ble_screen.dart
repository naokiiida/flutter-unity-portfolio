import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../providers/ble_provider.dart';

class BleScreen extends ConsumerStatefulWidget {
  const BleScreen({super.key});

  @override
  ConsumerState<BleScreen> createState() => _BleScreenState();
}

class _BleScreenState extends ConsumerState<BleScreen> {
  bool _permissionsGranted = false;

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    bool granted;
    if (Platform.isAndroid) {
      final statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
      ].request();
      granted = (statuses[Permission.bluetoothScan]?.isGranted ?? false) &&
          (statuses[Permission.bluetoothConnect]?.isGranted ?? false);
    } else {
      final status = await Permission.bluetooth.request();
      granted = status.isGranted;
    }
    if (mounted) setState(() => _permissionsGranted = granted);
  }

  @override
  Widget build(BuildContext context) {
    final ble = ref.watch(bleProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Bluetooth')),
      body: !_permissionsGranted
          ? _buildPermissionDenied(theme)
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (ble.status == BleStatus.connected) ...[
                  _buildConnectedCard(ble, theme),
                  const SizedBox(height: 24),
                ] else ...[
                  _buildOtaOnlyCard(theme),
                  const SizedBox(height: 24),
                ],
                _buildScanSection(ble, theme),
                if (ble.errorMessage != null) ...[
                  const SizedBox(height: 16),
                  _buildErrorCard(ble.errorMessage!, theme),
                ],
              ],
            ),
    );
  }

  Widget _buildPermissionDenied(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bluetooth_disabled,
                size: 64, color: theme.colorScheme.outline),
            const SizedBox(height: 16),
            Text('Bluetooth権限が必要です', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text('設定からBluetoothのアクセスを許可してください',
                style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: openAppSettings,
              child: const Text('設定を開く'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConnectedCard(BleState ble, ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.bluetooth_connected,
                    color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ble.connectedDevice?.platformName ?? 'Unknown Device',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'ID: ${ble.connectedDevice?.remoteId.str ?? ''}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
            if (ble.batteryLevel != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    ble.batteryLevel! > 20
                        ? Icons.battery_std
                        : Icons.battery_alert,
                    size: 20,
                    color: ble.batteryLevel! > 20
                        ? theme.colorScheme.primary
                        : theme.colorScheme.error,
                  ),
                  const SizedBox(width: 4),
                  Text('${ble.batteryLevel}%'),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () =>
                      ref.read(bleProvider.notifier).refreshBattery(),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('バッテリー更新'),
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: () => ref.read(bleProvider.notifier).disconnect(),
                  icon: const Icon(Icons.link_off, size: 18),
                  label: const Text('切断'),
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.error,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.pushNamed(context, '/ota'),
                icon: const Icon(Icons.system_update, size: 18),
                label: const Text('ファームウェア更新'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScanSection(BleState ble, ThemeData theme) {
    final isScanning = ble.status == BleStatus.scanning;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Bonded / system-connected devices
        if (ble.bondedDevices.isNotEmpty) ...[
          Text('ペアリング済み', style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          ...ble.bondedDevices.map(
            (d) => _buildBondedDeviceTile(d, ble.status, theme),
          ),
          const SizedBox(height: 16),
        ],
        // Scan controls
        Row(
          children: [
            Text('周辺デバイス', style: theme.textTheme.titleSmall),
            const Spacer(),
            if (isScanning)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: isScanning
                  ? () => ref.read(bleProvider.notifier).stopScan()
                  : () => ref.read(bleProvider.notifier).startScan(),
              icon: Icon(isScanning ? Icons.stop : Icons.search, size: 18),
              label: Text(isScanning ? '停止' : 'スキャン'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (ble.scanResults.isEmpty && !isScanning)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                'スキャンしてデバイスを検索',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ),
          )
        else
          ...ble.scanResults.map(
            (r) => _buildDeviceTile(r, ble.status, theme),
          ),
      ],
    );
  }

  Widget _buildBondedDeviceTile(
      BluetoothDevice device, BleStatus status, ThemeData theme) {
    final name = device.platformName.isNotEmpty
        ? device.platformName
        : device.remoteId.str;
    final isConnecting = status == BleStatus.connecting;
    return ListTile(
      leading:
          Icon(Icons.bluetooth_connected, color: theme.colorScheme.tertiary),
      title: Text(name),
      subtitle: Text(device.remoteId.str, style: theme.textTheme.bodySmall),
      trailing: isConnecting
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.chevron_right),
      onTap: isConnecting
          ? null
          : () => ref.read(bleProvider.notifier).connect(device),
    );
  }

  Widget _buildDeviceTile(
      ScanResult result, BleStatus status, ThemeData theme) {
    final name = result.advertisementData.advName;
    final isConnecting = status == BleStatus.connecting;
    return ListTile(
      leading: Icon(Icons.bluetooth, color: theme.colorScheme.primary),
      title: Text(name),
      subtitle: Text(
        '${result.device.remoteId.str}  RSSI: ${result.rssi}',
        style: theme.textTheme.bodySmall,
      ),
      trailing: isConnecting
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.chevron_right),
      onTap: isConnecting
          ? null
          : () => ref.read(bleProvider.notifier).connect(result.device),
    );
  }

  Widget _buildOtaOnlyCard(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(Icons.system_update,
                size: 40, color: theme.colorScheme.outline),
            const SizedBox(height: 8),
            Text('SYNC24 ファームウェア更新', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              'BLE DFUキーを押してからOTA更新を開始',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.outline),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => Navigator.pushNamed(context, '/ota'),
                icon: const Icon(Icons.system_update, size: 18),
                label: const Text('ファームウェア更新'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorCard(String message, ThemeData theme) {
    return Card(
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: theme.colorScheme.error),
            const SizedBox(width: 8),
            Expanded(
              child: Text(message,
                  style: TextStyle(color: theme.colorScheme.onErrorContainer)),
            ),
          ],
        ),
      ),
    );
  }
}
