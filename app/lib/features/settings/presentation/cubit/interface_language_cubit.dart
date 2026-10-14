import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/error/failure_mapper.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/settings/domain/repositories/interface_language_repository.dart';
import 'package:learnflex/features/settings/presentation/cubit/interface_language_state.dart';

/// The language the interface is drawn in: reads the saved choice, switches it,
/// and remembers a switch.
class InterfaceLanguageCubit extends Cubit<InterfaceLanguageState> {
  InterfaceLanguageCubit(this._languages)
    : super(const InterfaceLanguageState());

  final InterfaceLanguageRepository _languages;

  /// Reads the saved language. Called once, before the first frame, so the
  /// interface never draws a language it is about to leave.
  Future<void> load() async {
    try {
      final saved = await _languages.load();
      if (isClosed) return;
      _switch(saved, error: null);
    } catch (_) {
      // The fallback stands: the app opens in English rather than not opening.
    }
  }

  /// Switches the interface at once, then remembers the choice. A save that
  /// fails leaves the switch standing for this session and says why.
  Future<void> switchTo(String code) async {
    if (!interfaceLanguages.contains(code) || code == state.language) return;
    _switch(code, error: null);
    try {
      await _languages.save(code);
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(error: messageFor(error)));
    }
  }

  void _switch(String code, {required String? error}) =>
      emit(InterfaceLanguageState(language: code, error: error));
}
