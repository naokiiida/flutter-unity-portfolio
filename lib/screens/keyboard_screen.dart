import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_unity_widget_2/flutter_unity_widget_2.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../providers/app_state.dart';
import '../providers/keyboard_state.dart';
import '../widgets/keyboard_2d.dart';
import '../widgets/layer_selector.dart';

class KeyboardScreen extends ConsumerWidget {
  const KeyboardScreen({super.key});

  void _sendEvent(WidgetRef ref, Map<String, dynamic> event) {
    final controller = ref.read(appProvider).unityController;
    controller?.postMessage(
      'KeyboardController',
      'HandleEvent',
      jsonEncode(event),
    );
  }

  void _onKeyTap(WidgetRef ref, int index) {
    ref.read(keyboardProvider.notifier).pressKey(index);
    _sendEvent(ref, {'action': 'keyPress', 'keyIndex': index});
  }

  void _onLayerChange(WidgetRef ref, int layer) {
    ref.read(keyboardProvider.notifier).setLayer(layer);
    _sendEvent(ref, {'action': 'layerChange', 'layer': layer});
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                  },
                  useAndroidViewSurface: false,
                ),
              ),
            ),

            const SizedBox(height: 8),

            // Layer selector
            PointerInterceptor(
              child: LayerSelector(
                onLayerChanged: (layer) => _onLayerChange(ref, layer),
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
                    onKeyTap: (index) => _onKeyTap(ref, index),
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
