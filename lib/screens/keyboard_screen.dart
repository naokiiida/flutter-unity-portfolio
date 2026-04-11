import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_unity_widget_2/flutter_unity_widget_2.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../providers/app_state.dart';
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
    _syncBackground();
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
    final bg = Theme.of(context).scaffoldBackgroundColor;
    _sendEvent({
      'action': 'setBackground',
      'r': bg.r,
      'g': bg.g,
      'b': bg.b,
    });
  }

  void _onKeyTap(int index) {
    ref.read(keyboardProvider.notifier).pressKey(index);
    _sendEvent({'action': 'keyPress', 'keyIndex': index});
  }

  void _sendLabels(int layer) {
    final keymap = ref.read(keymapDataProvider).valueOrNull;
    if (keymap == null) return;
    _sendEvent({'action': 'setLabels', 'labels': keymap.labelsForLayer(layer)});
  }

  void _onLayerChange(int layer) {
    ref.read(keyboardProvider.notifier).setLayer(layer);
    _sendEvent({'action': 'layerChange', 'layer': layer});
    _sendLabels(layer);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Unity 3D view
            Expanded(
              flex: 5,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(16),
                ),
                child: UnityWidget(
                  onUnityCreated: (controller) {
                    controller.resume();
                    ref.read(appProvider.notifier).setUnityController(controller);
                    // Sync state after Unity is ready
                    Future.delayed(const Duration(milliseconds: 500), () {
                      _syncBackground();
                      _sendLabels(ref.read(keyboardProvider).currentLayer);
                    });
                  },
                  useAndroidViewSurface: false,
                ),
              ),
            ),

            const SizedBox(height: 8),

            // Layer selector
            PointerInterceptor(
              child: LayerSelector(
                onLayerChanged: _onLayerChange,
              ),
            ),

            const SizedBox(height: 8),

            // 2D keyboard tap area
            Expanded(
              flex: 3,
              child: PointerInterceptor(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Keyboard2D(
                    onKeyTap: _onKeyTap,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
