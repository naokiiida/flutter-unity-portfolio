import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'screens/ble_screen.dart';
import 'screens/keyboard_screen.dart';
import 'screens/ota_screen.dart';

void main() {
  runApp(const ProviderScope(child: App()));
}

class App extends StatelessWidget {
  const App({super.key});

  static const _seed = Color(0xFF4D80E6);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sync24 Viewer',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _seed,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _seed,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const KeyboardScreen(),
      routes: {
        '/ble': (context) => const BleScreen(),
        '/ota': (context) => const OtaScreen(),
      },
    );
  }
}
