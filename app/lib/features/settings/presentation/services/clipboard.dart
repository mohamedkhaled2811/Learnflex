import 'package:flutter/services.dart';

/// Puts [text] on the system clipboard, over whatever was there.
///
/// Fire and forget: nothing is waiting on the clipboard, and the widget asking
/// for a copy has already shown the reader what was copied.
void copyToClipboard(String text) =>
    Clipboard.setData(ClipboardData(text: text));
