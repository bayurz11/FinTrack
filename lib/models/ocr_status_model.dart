class OcrProviderStatus {
  final bool configured;
  final String model;
  final bool binaryFound;
  final String binaryPath;
  final bool runnerAvailable;

  const OcrProviderStatus({
    this.configured = false,
    this.model = '',
    this.binaryFound = false,
    this.binaryPath = '',
    this.runnerAvailable = false,
  });

  factory OcrProviderStatus.fromOpenAi(Map<String, dynamic> json) {
    return OcrProviderStatus(
      configured: _parseBool(json['configured']),
      model: json['model']?.toString() ?? '',
    );
  }

  factory OcrProviderStatus.fromLocal(Map<String, dynamic> json) {
    return OcrProviderStatus(
      configured: _parseBool(json['configured']),
      binaryFound: _parseBool(json['binary_found']),
      binaryPath: json['binary_path']?.toString() ?? '',
      runnerAvailable: _parseBool(json['runner_available']),
    );
  }
}

class OcrStatusModel {
  final bool available;
  final String mode;
  final OcrProviderStatus openai;
  final OcrProviderStatus local;

  const OcrStatusModel({
    required this.available,
    required this.mode,
    required this.openai,
    required this.local,
  });

  factory OcrStatusModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(json['data'])
        : <String, dynamic>{};
    return OcrStatusModel(
      available: _parseBool(data['available']),
      mode: data['mode']?.toString() ?? '',
      openai: OcrProviderStatus.fromOpenAi(
        data['openai'] is Map<String, dynamic>
            ? Map<String, dynamic>.from(data['openai'])
            : <String, dynamic>{},
      ),
      local: OcrProviderStatus.fromLocal(
        data['local'] is Map<String, dynamic>
            ? Map<String, dynamic>.from(data['local'])
            : <String, dynamic>{},
      ),
    );
  }
}

bool _parseBool(dynamic value) {
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    return normalized == 'true' ||
        normalized == '1' ||
        normalized == 'yes' ||
        normalized == 'available';
  }
  return false;
}
