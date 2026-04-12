import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum BleStatus { idle, scanning, connecting, connected, error }

class BleState {
  final BleStatus status;
  final List<ScanResult> scanResults;
  final List<BluetoothDevice> bondedDevices;
  final BluetoothDevice? connectedDevice;
  final int? batteryLevel;
  final String? errorMessage;

  const BleState({
    this.status = BleStatus.idle,
    this.scanResults = const [],
    this.bondedDevices = const [],
    this.connectedDevice,
    this.batteryLevel,
    this.errorMessage,
  });

  BleState copyWith({
    BleStatus? status,
    List<ScanResult>? scanResults,
    List<BluetoothDevice>? bondedDevices,
    BluetoothDevice? connectedDevice,
    int? batteryLevel,
    String? errorMessage,
    bool clearDevice = false,
    bool clearBattery = false,
    bool clearError = false,
  }) =>
      BleState(
        status: status ?? this.status,
        scanResults: scanResults ?? this.scanResults,
        bondedDevices: bondedDevices ?? this.bondedDevices,
        connectedDevice:
            clearDevice ? null : (connectedDevice ?? this.connectedDevice),
        batteryLevel: clearBattery ? null : (batteryLevel ?? this.batteryLevel),
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      );
}

class BleNotifier extends StateNotifier<BleState> {
  BleNotifier() : super(const BleState());

  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<BluetoothConnectionState>? _connectionSub;

  Future<void> startScan() async {
    if (state.status == BleStatus.scanning) return;

    // Fetch bonded (paired) and system-connected devices first
    List<BluetoothDevice> bonded = [];
    try {
      bonded = await FlutterBluePlus.bondedDevices;
      // Also include devices connected at the system level
      final systemDevices = await FlutterBluePlus.systemDevices([]);
      final bondedIds = bonded.map((d) => d.remoteId).toSet();
      for (final d in systemDevices) {
        if (!bondedIds.contains(d.remoteId)) bonded.add(d);
      }
    } catch (_) {}

    state = state.copyWith(
      status: BleStatus.scanning,
      scanResults: [],
      bondedDevices: bonded,
      clearError: true,
    );

    _scanSub?.cancel();
    _scanSub = FlutterBluePlus.onScanResults.listen(
      (results) {
        final filtered = results
            .where((r) => r.advertisementData.advName.isNotEmpty)
            .toList();
        state = state.copyWith(scanResults: filtered);
      },
      onError: (e) {
        state = state.copyWith(
          status: BleStatus.error,
          errorMessage: e.toString(),
        );
      },
    );

    await FlutterBluePlus.startScan(timeout: const Duration(seconds: 10));

    if (state.status == BleStatus.scanning) {
      state = state.copyWith(status: BleStatus.idle);
    }
  }

  Future<void> stopScan() async {
    await FlutterBluePlus.stopScan();
    _scanSub?.cancel();
    _scanSub = null;
    state = state.copyWith(status: BleStatus.idle);
  }

  Future<void> connect(BluetoothDevice device) async {
    if (state.status == BleStatus.connecting ||
        state.status == BleStatus.connected) return;

    state = state.copyWith(
      status: BleStatus.connecting,
      clearError: true,
    );

    try {
      _connectionSub?.cancel();
      _connectionSub = device.connectionState.listen((connState) {
        if (connState == BluetoothConnectionState.disconnected) {
          state = state.copyWith(
            status: BleStatus.idle,
            clearDevice: true,
            clearBattery: true,
          );
          _connectionSub?.cancel();
          _connectionSub = null;
        }
      });

      await device.connect(timeout: const Duration(seconds: 15));

      if (!mounted) return;
      state = state.copyWith(
        status: BleStatus.connected,
        connectedDevice: device,
      );

      await _readBattery(device);
    } on FlutterBluePlusException catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        status: BleStatus.error,
        errorMessage: e.description,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        status: BleStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> _readBattery(BluetoothDevice device) async {
    try {
      final services = await device.discoverServices();
      BluetoothCharacteristic? battChar;
      for (final s in services) {
        if (s.uuid == Guid('180f')) {
          for (final c in s.characteristics) {
            if (c.uuid == Guid('2a19')) {
              battChar = c;
            }
          }
        }
      }
      if (battChar == null) return;
      final val = await battChar.read();
      if (val.isNotEmpty && mounted) {
        state = state.copyWith(batteryLevel: val[0]);
      }
    } catch (_) {
      // Battery Service not available — graceful degrade
    }
  }

  Future<void> refreshBattery() async {
    final device = state.connectedDevice;
    if (device == null) return;
    await _readBattery(device);
  }

  Future<void> disconnect() async {
    final device = state.connectedDevice;
    if (device == null) return;
    await device.disconnect();
    _connectionSub?.cancel();
    _connectionSub = null;
    if (mounted) {
      state = state.copyWith(
        status: BleStatus.idle,
        clearDevice: true,
        clearBattery: true,
      );
    }
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    _connectionSub?.cancel();
    super.dispose();
  }
}

final bleProvider = StateNotifierProvider<BleNotifier, BleState>(
  (ref) => BleNotifier(),
);
