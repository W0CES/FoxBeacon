/// Public release policy. Developer diagnostics require an explicit build flag.
const foxDeveloperTools = bool.fromEnvironment('FOX_DEVELOPER_TOOLS');

/// The shared vendor Bluetooth service identifies a radio family, not a model.
/// Restrict the public hunt picker to the two tested model names. A custom
/// Bluetooth alias may need to be restored to the radio's factory name.
bool isFoxReleaseRadioName(String name) {
  final normalized = name.trim().toUpperCase();
  return RegExp(
        r'(^|[^A-Z0-9])(UV-PRO|VR-N76)(?![A-Z0-9])',
      ).hasMatch(normalized) ||
      normalized == 'UV-P'; // Known truncated UV-PRO name.
}
