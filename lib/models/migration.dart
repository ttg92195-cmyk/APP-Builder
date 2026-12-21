/// JSON package versioning & migration policy.
///
/// The `version` field inside a `.mapp.json` file tells the loader which
/// schema generation it is looking at. Migration is a chain of small pure
/// functions - never a "big bang" rewrite - so old exports keep loading
/// forever.
///
/// To add version 2 in the future:
///   1. Bump [kCurrentPackageVersion] to 2.
///   2. Write `Map<String, dynamic> _migrateV1ToV2(Map<String, dynamic> pkg)`.
///   3. Insert `if (version < 2) pkg = _migrateV1ToV2(pkg);` in the chain below.
library;

import '../core/json_utils.dart';

const int kCurrentPackageVersion = 1;

/// Normalizes any package map (any version) into the current schema.
Map<String, dynamic> migratePackageJson(Map<String, dynamic> json) {
  var pkg = asStringKeyedMap(deepCopyJson(json));
  final version = toNum(pkg['version'], 0).toInt();

  // v0 / pre-versioned packages -> v1: make sure required containers exist.
  if (version < 1) {
    pkg['meta'] = asStringKeyedMap(pkg['meta']);
    pkg['state'] = asStringKeyedMap(pkg['state']);
    pkg['screens'] = asStringKeyedMap(pkg['screens']);
  }

  // Future migration chain (kept as documentation):
  // if (version < 2) pkg = _migrateV1ToV2(pkg);

  pkg['version'] = kCurrentPackageVersion;
  return pkg;
}
