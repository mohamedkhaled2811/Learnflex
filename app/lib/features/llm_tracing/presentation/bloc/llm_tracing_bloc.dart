import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/features/llm_tracing/domain/llm_tracing_repository.dart';

enum LlmTracingStatus { initial, loading, ready, saving }

sealed class LlmTracingEvent {
  const LlmTracingEvent();
}

final class LlmTracingLoadRequested extends LlmTracingEvent {
  const LlmTracingLoadRequested();
}

final class LlmTracingEnabledChanged extends LlmTracingEvent {
  const LlmTracingEnabledChanged(this.enabled);

  final bool enabled;
}

class LlmTracingState extends Equatable {
  const LlmTracingState({
    this.status = LlmTracingStatus.initial,
    this.enabled = false,
    this.logFilePath,
    this.error,
  });

  final LlmTracingStatus status;
  final bool enabled;
  final String? logFilePath;
  final String? error;

  LlmTracingState copyWith({
    LlmTracingStatus? status,
    bool? enabled,
    String? logFilePath,
    bool replaceLogFilePath = false,
    String? error,
    bool clearError = false,
  }) => LlmTracingState(
    status: status ?? this.status,
    enabled: enabled ?? this.enabled,
    logFilePath: replaceLogFilePath ? logFilePath : this.logFilePath,
    error: clearError ? null : error ?? this.error,
  );

  @override
  List<Object?> get props => [status, enabled, logFilePath, error];
}

class LlmTracingBloc extends Bloc<LlmTracingEvent, LlmTracingState> {
  LlmTracingBloc(this._repository) : super(const LlmTracingState()) {
    on<LlmTracingLoadRequested>(_load);
    on<LlmTracingEnabledChanged>(_setEnabled);
  }

  final LlmTracingRepository _repository;

  Future<void> _load(
    LlmTracingLoadRequested event,
    Emitter<LlmTracingState> emit,
  ) async {
    emit(state.copyWith(status: LlmTracingStatus.loading, clearError: true));
    try {
      final settings = await _repository.load();
      emit(
        state.copyWith(
          status: LlmTracingStatus.ready,
          enabled: settings.enabled,
          logFilePath: settings.logFilePath,
          replaceLogFilePath: true,
          clearError: true,
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          status: LlmTracingStatus.ready,
          error: _message(error),
        ),
      );
    }
  }

  Future<void> _setEnabled(
    LlmTracingEnabledChanged event,
    Emitter<LlmTracingState> emit,
  ) async {
    if (state.status != LlmTracingStatus.ready) return;
    final previous = state;
    emit(state.copyWith(status: LlmTracingStatus.saving, clearError: true));
    try {
      final settings = await _repository.setEnabled(event.enabled);
      emit(
        state.copyWith(
          status: LlmTracingStatus.ready,
          enabled: settings.enabled,
          logFilePath: settings.logFilePath,
          replaceLogFilePath: true,
          clearError: true,
        ),
      );
    } catch (error) {
      emit(
        previous.copyWith(
          status: LlmTracingStatus.ready,
          error: _message(error),
        ),
      );
    }
  }

  String _message(Object error) =>
      error is Failure ? error.message : error.toString();
}
