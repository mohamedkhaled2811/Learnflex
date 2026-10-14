import 'package:equatable/equatable.dart';
import 'package:learnflex/core/state/unset.dart';
import 'package:learnflex/core/strings/l10n.dart';

/// The language the interface is drawn in, and what the last save did.
class InterfaceLanguageState extends Equatable {
  const InterfaceLanguageState({this.language = defaultLanguage, this.error});

  /// The code the interface is drawn in: one of [interfaceLanguages].
  final String language;

  /// Why the last save failed. The switch itself still stands, and the next
  /// switch clears this.
  final String? error;

  InterfaceLanguageState copyWith({String? language, Object? error = unset}) =>
      InterfaceLanguageState(
        language: language ?? this.language,
        error: identical(error, unset) ? this.error : error as String?,
      );

  @override
  List<Object?> get props => [language, error];
}
