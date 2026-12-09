import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/state/app_cubit.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/settings/domain/repositories/interface_language_repository.dart';
import 'package:learnflex/features/settings/presentation/cubit/interface_language_state.dart';

/// The language the interface is drawn in: reads the saved choice, switches it,
/// and remembers a switch.
class InterfaceLanguageCubit extends AppCubit<InterfaceLanguageState> {
  InterfaceLanguageCubit(this._languages)
    : super(const InterfaceLanguageState());

  final InterfaceLanguageRepository _languages;

  /// Reads the saved language. Called once, before the first frame, so the
  /// interface never draws a language it is about to leave. The fallback stands
  /// when nothing can be read: the app opens in English rather than not opening.
  Future<void> load() async {
    final result = await _languages.load();
    if (isClosed) return;
    if (result case Right(value: final saved)) _switch(saved, error: null);
  }

  /// Switches the interface at once, then remembers the choice. A save that
  /// fails leaves the switch standing for this session and says why.
  Future<void> switchTo(String code) async {
    if (!interfaceLanguages.contains(code) || code == state.language) return;
    _switch(code, error: null);
    final result = await _languages.save(code);
    if (isClosed) return;
    if (result case Left(value: final failure)) {
      emit(state.copyWith(error: failure.message));
    }
  }

  void _switch(String code, {required String? error}) =>
      emit(InterfaceLanguageState(language: code, error: error));
}
