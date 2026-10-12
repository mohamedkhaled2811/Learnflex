import 'package:equatable/equatable.dart';

class LlmTraceSettings extends Equatable {
  const LlmTraceSettings({required this.enabled, required this.logFilePath});

  final bool enabled;
  final String? logFilePath;

  @override
  List<Object?> get props => [enabled, logFilePath];
}

abstract interface class LlmTracingRepository {
  Future<LlmTraceSettings> load();

  Future<LlmTraceSettings> setEnabled(bool enabled);
}
