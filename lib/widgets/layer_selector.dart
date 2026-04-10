import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/keyboard_state.dart';

class LayerSelector extends ConsumerWidget {
  final void Function(int layer) onLayerChanged;

  const LayerSelector({super.key, required this.onLayerChanged});

  static const _colors = [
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
    final current = ref.watch(keyboardProvider).currentLayer;

    return keymapAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Text('Error: $e'),
      data: (keymap) => SizedBox(
        height: 36,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: keymap.layerCount,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (context, i) {
            final selected = i == current;
            final color = _colors[i % _colors.length];
            return ChoiceChip(
              label: Text(
                keymap.layerNames[i],
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? Colors.white : null,
                ),
              ),
              selected: selected,
              selectedColor: color,
              onSelected: (_) => onLayerChanged(i),
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 4),
            );
          },
        ),
      ),
    );
  }
}
