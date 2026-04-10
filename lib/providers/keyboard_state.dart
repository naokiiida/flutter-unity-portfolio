import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class KeyLayout {
  final double x, y;
  const KeyLayout(this.x, this.y);
}

class KeymapData {
  final List<KeyLayout> keys;
  final List<String> layerNames;
  final List<List<String>> layers;

  const KeymapData({
    required this.keys,
    required this.layerNames,
    required this.layers,
  });

  int get keyCount => keys.length;
  int get layerCount => layerNames.length;

  List<String> labelsForLayer(int layer) =>
      layer < layers.length ? layers[layer] : List.filled(keyCount, '');

  factory KeymapData.fromJson(Map<String, dynamic> json) {
    final keyList = (json['layout']['keys'] as List)
        .map((k) => KeyLayout(
              (k['x'] as num).toDouble(),
              (k['y'] as num).toDouble(),
            ))
        .toList();

    final layerNames = (json['layer_names'] as List).cast<String>();
    final layers = (json['layers'] as List)
        .map((l) => (l as List).cast<String>())
        .toList();

    return KeymapData(keys: keyList, layerNames: layerNames, layers: layers);
  }
}

final keymapDataProvider = FutureProvider<KeymapData>((ref) async {
  final raw = await rootBundle.loadString('assets/keymap.json');
  return KeymapData.fromJson(jsonDecode(raw));
});

class KeyboardState {
  final int currentLayer;
  final Set<int> pressedKeys;

  const KeyboardState({this.currentLayer = 0, this.pressedKeys = const {}});

  KeyboardState copyWith({int? currentLayer, Set<int>? pressedKeys}) =>
      KeyboardState(
        currentLayer: currentLayer ?? this.currentLayer,
        pressedKeys: pressedKeys ?? this.pressedKeys,
      );
}

class KeyboardNotifier extends StateNotifier<KeyboardState> {
  KeyboardNotifier() : super(const KeyboardState());

  void setLayer(int layer) => state = state.copyWith(currentLayer: layer);

  void pressKey(int index) {
    state = state.copyWith(pressedKeys: {...state.pressedKeys, index});
    Future.delayed(const Duration(milliseconds: 160), () {
      if (mounted) {
        state = state.copyWith(
          pressedKeys: {...state.pressedKeys}..remove(index),
        );
      }
    });
  }
}

final keyboardProvider =
    StateNotifierProvider<KeyboardNotifier, KeyboardState>(
  (ref) => KeyboardNotifier(),
);
