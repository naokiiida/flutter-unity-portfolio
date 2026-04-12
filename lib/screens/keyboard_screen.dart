import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_unity_widget_2/flutter_unity_widget_2.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../providers/app_state.dart';
import '../providers/ble_provider.dart';
import '../providers/keyboard_state.dart';
import '../widgets/keyboard_2d.dart';
import '../widgets/layer_selector.dart';

class KeyboardScreen extends ConsumerStatefulWidget {
  const KeyboardScreen({super.key});

  @override
  ConsumerState<KeyboardScreen> createState() => _KeyboardScreenState();
}

class _KeyboardScreenState extends ConsumerState<KeyboardScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    // Wait for theme rebuild before reading colors
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncBackground();
    });
  }

  void _sendEvent(Map<String, dynamic> event) {
    final controller = ref.read(appProvider).unityController;
    controller?.postMessage(
      'KeyboardController',
      'HandleEvent',
      jsonEncode(event),
    );
  }

  void _syncBackground() {
    final brightness = Theme.of(context).brightness;
    // Send explicit values based on brightness to avoid timing issues
    final isDark = brightness == Brightness.dark;
    _sendEvent({
      'action': 'setBackground',
      'r': isDark ? 0.07 : 0.98,
      'g': isDark ? 0.07 : 0.98,
      'b': isDark ? 0.09 : 0.99,
    });
  }

  void _sendLabels(int layer) {
    final keymap = ref.read(keymapDataProvider).valueOrNull;
    if (keymap == null) return;
    _sendEvent({'action': 'setLabels', 'labels': keymap.labelsForLayer(layer)});
  }

  void _onKeyTap(int index) {
    ref.read(keyboardProvider.notifier).pressKey(index);
    _sendEvent({'action': 'keyPress', 'keyIndex': index});
  }

  void _onLayerChange(int layer) {
    ref.read(keyboardProvider.notifier).setLayer(layer);
    _sendEvent({'action': 'layerChange', 'layer': layer});
    _sendLabels(layer);
  }

  Widget _buildUnityView() {
    return UnityWidget(
      onUnityCreated: (controller) {
        controller.resume();
        ref.read(appProvider.notifier).setUnityController(controller);
        Future.delayed(const Duration(milliseconds: 800), () {
          if (mounted) {
            _syncBackground();
            _sendLabels(ref.read(keyboardProvider).currentLayer);
          }
        });
      },
      useAndroidViewSurface: false,
    );
  }

  Widget _buildControls() {
    return PointerInterceptor(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 6),
          LayerSelector(onLayerChanged: _onLayerChange),
          const SizedBox(height: 6),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Keyboard2D(onKeyTap: _onKeyTap),
            ),
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bleStatus = ref.watch(bleProvider.select((s) => s.status));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sync24'),
        actions: [
          IconButton(
            icon: Icon(
              bleStatus == BleStatus.connected
                  ? Icons.bluetooth_connected
                  : Icons.bluetooth,
              color: bleStatus == BleStatus.connected
                  ? Theme.of(context).colorScheme.primary
                  : null,
            ),
            onPressed: () => Navigator.pushNamed(context, '/ble'),
          ),
        ],
      ),
      body: SafeArea(
        child: OrientationBuilder(
          builder: (context, orientation) {
            if (orientation == Orientation.landscape) {
              return Row(
                children: [
                  // Unity 3D view — left half
                  Expanded(flex: 1, child: _buildUnityView()),
                  // Controls — right half
                  Expanded(flex: 1, child: _buildControls()),
                ],
              );
            }
            // Portrait
            return Column(
              children: [
                Expanded(flex: 5, child: _buildUnityView()),
                const SizedBox(height: 6),
                Expanded(flex: 4, child: _buildControls()),
              ],
            );
          },
        ),
      ),
    );
  }
}
