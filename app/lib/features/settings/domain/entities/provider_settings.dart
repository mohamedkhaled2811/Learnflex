import 'package:equatable/equatable.dart';

/// The provider families the base-URL field starts from. Each one fills in an
/// address and nothing else: the model names belong to whichever server is
/// answered, so they are cleared when the preset changes.
enum ProviderPreset {
  ollama,
  lmStudio,
  openai,
  openRouter,
  custom;

  /// The preset the sidecar stores when nothing was chosen. A name it does not
  /// use is read as [custom] — the one preset that has no address of its own,
  /// so nothing is assumed about where the reader is pointing.
  static ProviderPreset fromWire(String? wire) => switch (wire) {
    'ollama' => ProviderPreset.ollama,
    'lmstudio' => ProviderPreset.lmStudio,
    'openai' => ProviderPreset.openai,
    'openrouter' => ProviderPreset.openRouter,
    _ => ProviderPreset.custom,
  };
}

extension ProviderPresetAddress on ProviderPreset {
  /// The address this preset fills in, or null for [ProviderPreset.custom],
  /// which is whatever the reader types.
  String? get baseUrl => switch (this) {
    ProviderPreset.ollama => 'http://localhost:11434/v1',
    ProviderPreset.lmStudio => 'http://localhost:1234/v1',
    ProviderPreset.openai => 'https://api.openai.com/v1',
    ProviderPreset.openRouter => 'https://openrouter.ai/api/v1',
    ProviderPreset.custom => null,
  };

  /// The name the sidecar stores this preset under.
  String get wireName => switch (this) {
    ProviderPreset.ollama => 'ollama',
    ProviderPreset.lmStudio => 'lmstudio',
    ProviderPreset.openai => 'openai',
    ProviderPreset.openRouter => 'openrouter',
    ProviderPreset.custom => 'custom',
  };
}

/// The hosts that are the machine the app is running on.
const localHosts = {'localhost', '127.0.0.1', '::1', '0.0.0.0'};

/// The host [baseUrl] names, or an empty string when it names none.
String hostOf(String baseUrl) => Uri.tryParse(baseUrl)?.host ?? '';

/// Whether [baseUrl] points at another machine, which is what the notice about
/// subtitle text and questions leaving this computer is drawn from. An address
/// that names no host counts as remote: nothing is known about it, and the
/// notice is the safer thing to show.
bool isRemoteBaseUrl(String baseUrl) => !localHosts.contains(hostOf(baseUrl));

/// Which server the app talks to, and what it is to be told to do.
class ProviderSettings extends Equatable {
  const ProviderSettings({
    this.preset = ProviderPreset.ollama,
    required this.baseUrl,
    this.analysisModel = '',
    this.chatModel = '',
    this.apiKeySet = false,
  });

  final ProviderPreset preset;

  /// Where the server is; what the preset filled in, or what the reader typed.
  final String baseUrl;

  final String analysisModel;

  /// The model questions are answered with. Empty when the analysis model
  /// answers them too, which is how the sidecar spells it.
  final String chatModel;

  /// Whether a key is held in the OS keychain. The key itself never reaches the
  /// app: the sidecar only says whether there is one.
  final bool apiKeySet;

  ProviderSettings copyWith({
    ProviderPreset? preset,
    String? baseUrl,
    String? analysisModel,
    String? chatModel,
    bool? apiKeySet,
  }) => ProviderSettings(
    preset: preset ?? this.preset,
    baseUrl: baseUrl ?? this.baseUrl,
    analysisModel: analysisModel ?? this.analysisModel,
    chatModel: chatModel ?? this.chatModel,
    apiKeySet: apiKeySet ?? this.apiKeySet,
  );

  @override
  List<Object?> get props => [
    preset,
    baseUrl,
    analysisModel,
    chatModel,
    apiKeySet,
  ];
}
