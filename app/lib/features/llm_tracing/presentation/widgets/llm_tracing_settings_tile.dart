import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/features/llm_tracing/presentation/bloc/llm_tracing_bloc.dart';

class LlmTracingSettingsTile extends StatelessWidget {
  const LlmTracingSettingsTile({super.key});

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<LlmTracingBloc, LlmTracingState>(
    builder: (context, state) {
      final ready = state.status == LlmTracingStatus.ready;
      final busyStatus = switch (state.status) {
        LlmTracingStatus.loading => 'Loading tracing settings…',
        LlmTracingStatus.saving => 'Saving…',
        _ => null,
      };

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The tile sits in the settings screen's glass panel, whose DecoratedBox paints the
          // background. ListTile draws its ink splash on the nearest Material ancestor, so without
          // this transparent one the splash would land under that panel (and debug asserts about it).
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('LLM request tracing'),
              subtitle: Text(
                state.enabled
                    ? 'Exact prompts, model responses, timing, and failures are saved locally.'
                    : 'Save exact prompts, model responses, timing, and failures to a local log file.',
              ),
              value: state.enabled,
              onChanged: ready
                  ? (enabled) => context.read<LlmTracingBloc>().add(
                      LlmTracingEnabledChanged(enabled),
                    )
                  : null,
            ),
          ),
          if (busyStatus case final status?)
            Padding(
              padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
              child: Text(
                status,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          if (state.enabled)
            if (state.logFilePath case final path?)
              Padding(
                padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
                child: SelectableText(
                  path,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          if (state.error case final error?)
            Padding(
              padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
              child: Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      );
    },
  );
}
