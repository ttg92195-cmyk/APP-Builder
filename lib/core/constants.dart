/// Global, dependency-free constants for MiniAppForge.
///
/// Keep this file free of Flutter imports so pure-Dart code
/// (models, templates, tests) can use it too.
library;

const String kAppTitle = 'MiniAppForge';

/// Storage keys used with SharedPreferences.
const String kLibraryStorageKey = 'mf_library_v1';
const String kDraftStorageKey = 'mf_draft_v1';

/// Runtime safety limits.
const int kMaxNavDepth = 20;
const int kMaxScreensPerApp = 32;
const int kMaxBlocksPerScreen = 64;

/// Default look & feel for newly created mini-apps.
const String kDefaultAccentHex = '#00E5FF';
const double kDefaultRadius = 16.0;

/// Preset accent colors offered in the Create Wizard.
const List<String> kAccentPresets = <String>[
  '#00E5FF',
  '#B388FF',
  '#FF6EC7',
  '#06D6A0',
  '#FFD166',
  '#FF8A65',
];
