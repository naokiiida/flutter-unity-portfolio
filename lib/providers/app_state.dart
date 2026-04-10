import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_unity_widget_2/flutter_unity_widget_2.dart';

class AppState {
  final bool unityReady;
  final UnityWidgetController? unityController;

  const AppState({this.unityReady = false, this.unityController});

  AppState copyWith({bool? unityReady, UnityWidgetController? unityController}) =>
      AppState(
        unityReady: unityReady ?? this.unityReady,
        unityController: unityController ?? this.unityController,
      );
}

class AppNotifier extends StateNotifier<AppState> {
  AppNotifier() : super(const AppState());

  void setUnityController(UnityWidgetController controller) {
    state = state.copyWith(unityReady: true, unityController: controller);
  }
}

final appProvider = StateNotifierProvider<AppNotifier, AppState>(
  (ref) => AppNotifier(),
);
