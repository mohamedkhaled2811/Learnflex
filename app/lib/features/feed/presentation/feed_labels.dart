import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/chat/domain/entities/ask_about.dart';

/// The words a question is about, as the interface reads them. This is the only place an
/// [AskAbout] becomes words for a learner.
///
/// What the model is told about the same words is [AskAbout.selection], which is a
/// different sentence on purpose: a prompt is not a place for translated copy.
String aboutLabel(AppLocalizations l10n, AskAbout about) =>
    l10n.wordInLine(about.words, about.line);
