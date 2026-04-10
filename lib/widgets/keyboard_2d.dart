import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/keyboard_state.dart';

class Keyboard2D extends ConsumerWidget {
  final void Function(int index) onKeyTap;

  const Keyboard2D({super.key, required this.onKeyTap});

  static const _layerColors = [
    Color(0xFF8E8F99),
    Color(0xFF4D80E6),
    Color(0xFF33B3B3),
    Color(0xFF9959CC),
    Color(0xFFE6992E),
    Color(0xFFE66699),
    Color(0xFF4DC773),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keymapAsync = ref.watch(keymapDataProvider);

    return keymapAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Text('Error: $e'),
      data: (keymap) => _buildKeyboard(context, ref, keymap),
    );
  }

  Widget _buildKeyboard(BuildContext context, WidgetRef ref, KeymapData keymap) {
    final state = ref.watch(keyboardProvider);
    final labels = keymap.labelsForLayer(state.currentLayer);
    final color = _layerColors[state.currentLayer % _layerColors.length];
    final scheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Calculate key size from available width
        // Layout spans x=1..11 with gap at 6, so total width = 12 units
        final unitSize = constraints.maxWidth / 13.0;
        final keySize = unitSize * 0.92;
        final totalHeight = unitSize * 4.2;

        return SizedBox(
          height: totalHeight,
          child: Stack(
            children: List.generate(keymap.keyCount, (i) {
              final k = keymap.keys[i];
              final label = i < labels.length ? labels[i] : '';
              final pressed = state.pressedKeys.contains(i);

              return Positioned(
                left: k.x * unitSize,
                top: k.y * unitSize,
                child: GestureDetector(
                  onTapDown: (_) => onKeyTap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 100),
                    width: keySize,
                    height: keySize,
                    decoration: BoxDecoration(
                      color: pressed
                          ? color
                          : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(unitSize * 0.12),
                      border: Border.all(
                        color: color.withValues(alpha: 0.4),
                        width: 1.0,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: unitSize * 0.3,
                        fontWeight: FontWeight.w500,
                        color: pressed
                            ? scheme.onPrimary
                            : scheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                    ),
                  ),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
