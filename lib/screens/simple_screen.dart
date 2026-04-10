import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_unity_widget_2/flutter_unity_widget_2.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

class SimpleScreen extends StatefulWidget {
  const SimpleScreen({super.key});

  @override
  State<SimpleScreen> createState() => _SimpleScreenState();
}

class _SimpleScreenState extends State<SimpleScreen> {
  UnityWidgetController? _unity;
  int _currentLayer = 0;
  final _random = Random();

  static const _layerNames = ['Base', 'Nav', 'Mouse', 'Media', 'Num', 'Sym', 'Fun'];
  static const _layerColors = [
    Color(0xFF8E8F99), // Base
    Color(0xFF4D80E6), // Nav
    Color(0xFF33B3B3), // Mouse
    Color(0xFF9959CC), // Media
    Color(0xFFE6992E), // Num
    Color(0xFFE66699), // Sym
    Color(0xFF4DC773), // Fun
  ];

  @override
  void dispose() {
    _unity?.dispose();
    super.dispose();
  }

  void _sendEvent(Map<String, dynamic> event) {
    _unity?.postMessage(
      'KeyboardController',
      'HandleEvent',
      jsonEncode(event),
    );
  }

  void _onKeyPress(int index) {
    _sendEvent({'action': 'keyPress', 'keyIndex': index});
  }

  void _onLayerChange(int layer) {
    setState(() => _currentLayer = layer);
    _sendEvent({'action': 'layerChange', 'layer': layer});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Keyboard Viewer'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Unity 3D view
          Expanded(
            flex: 3,
            child: UnityWidget(
              onUnityCreated: (controller) {
                controller.resume();
                _unity = controller;
              },
              useAndroidViewSurface: false,
            ),
          ),

          // Controls
          PointerInterceptor(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Layer buttons
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _layerNames.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (context, i) {
                        final selected = i == _currentLayer;
                        return ChoiceChip(
                          label: Text(
                            _layerNames[i],
                            style: TextStyle(
                              fontSize: 12,
                              color: selected ? Colors.white : null,
                            ),
                          ),
                          selected: selected,
                          selectedColor: _layerColors[i],
                          onSelected: (_) => _onLayerChange(i),
                          visualDensity: VisualDensity.compact,
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Key press buttons
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonal(
                          onPressed: () => _onKeyPress(_random.nextInt(36)),
                          child: const Text('Random Key'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonal(
                          onPressed: () {
                            // Press keys 0-4 in sequence
                            for (int i = 0; i < 5; i++) {
                              Future.delayed(
                                Duration(milliseconds: i * 120),
                                () => _onKeyPress(i),
                              );
                            }
                          },
                          child: const Text('Sequence'),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
