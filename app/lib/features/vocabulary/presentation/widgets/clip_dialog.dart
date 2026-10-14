import 'package:flutter/material.dart';
import 'package:learnflex/core/widgets/clip_view.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/vocabulary/domain/entities/vocab_entry.dart';

/// A small glass popup with the saved word's clip.
Future<void> showClipDialog(BuildContext context, VocabEntry entry) =>
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: GlassPanel(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.term,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    CtlButton(
                      label: 'Close',
                      onPressed: () => Navigator.pop(context),
                      child: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipView(
                  path: entry.mediaPath ?? '',
                  from: entry.clipFrom,
                  to: entry.clipTo,
                  playable: entry.canPlay,
                  sentence: entry.sentence,
                  term: entry.term,
                ),
              ],
            ),
          ),
        ),
      ),
    );
