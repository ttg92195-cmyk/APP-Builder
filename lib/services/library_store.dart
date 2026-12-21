/// Persistence for the app library and the in-progress wizard draft.
///
/// Uses SharedPreferences with two JSON keys - small data, zero native
/// setup, easy to inspect.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../core/json_utils.dart';
import '../models/models.dart';

class LibraryStore extends ChangeNotifier {
  LibraryStore(this._prefs);

  final SharedPreferences _prefs;
  final List<MiniAppPackage> _apps = <MiniAppPackage>[];
  Map<String, dynamic>? _draft;

  /// Saved mini-apps (newest first).
  List<MiniAppPackage> get apps => List<MiniAppPackage>.unmodifiable(_apps);

  /// The saved wizard draft, or null.
  Map<String, dynamic>? get savedDraft =>
      _draft == null ? null : asStringKeyedMap(deepCopyJson(_draft));

  /// Loads library + draft from storage. Call once at startup.
  Future<void> load() async {
    _apps
      ..clear()
      ..addAll(_parseLibrary(_prefs.getString(kLibraryStorageKey)));
    _draft = _parseDraft(_prefs.getString(kDraftStorageKey));
    notifyListeners();
  }

  List<MiniAppPackage> _parseLibrary(String? raw) {
    if (raw == null || raw.isEmpty) return <MiniAppPackage>[];
    try {
      final decoded = jsonDecode(raw);
      final out = <MiniAppPackage>[];
      for (final entry in asList(decoded)) {
        try {
          out.add(MiniAppPackage.fromJson(
              migratePackageJson(asStringKeyedMap(entry))));
        } catch (_) {
          // Skip a corrupted entry instead of failing the whole library.
        }
      }
      return out;
    } catch (_) {
      return <MiniAppPackage>[];
    }
  }

  Map<String, dynamic>? _parseDraft(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return decodeJsonMap(raw);
  }

  Future<void> _persist() async {
    final encoded = jsonEncode(<Map<String, dynamic>>[
      for (final app in _apps) app.toJson(),
    ]);
    await _prefs.setString(kLibraryStorageKey, encoded);
  }

  // -- library CRUD ----------------------------------------------------------

  Future<void> addApp(MiniAppPackage app) async {
    _apps.insert(0, app);
    await _persist();
    notifyListeners();
  }

  /// Replaces the app with the same [MiniAppPackage.appId].
  Future<void> updateApp(MiniAppPackage app) async {
    final index = _apps.indexWhere((a) => a.appId == app.appId);
    if (index == -1) {
      await addApp(app);
      return;
    }
    _apps[index] = app;
    await _persist();
    notifyListeners();
  }

  Future<void> duplicateApp(String appId) async {
    final index = _apps.indexWhere((a) => a.appId == appId);
    if (index == -1) return;
    final source = _apps[index];
    final copy = source.deepCopy().withAppId(newAppId());
    final renamed = _renameCopy(copy, '${source.meta.name} (Copy)');
    _apps.insert(index + 1, renamed);
    await _persist();
    notifyListeners();
  }

  MiniAppPackage _renameCopy(MiniAppPackage app, String newName) {
    final meta = MiniAppMeta(
      name: newName,
      entryScreen: app.meta.entryScreen,
      theme: app.meta.theme,
      templateId: app.meta.templateId,
      wizardValues: app.meta.wizardValues,
    );
    return MiniAppPackage(
      appId: app.appId,
      version: app.version,
      meta: meta,
      state: app.state,
      screens: app.screens,
    );
  }

  Future<void> deleteApp(String appId) async {
    _apps.removeWhere((a) => a.appId == appId);
    await _persist();
    notifyListeners();
  }

  bool appIdExists(String appId) => _apps.any((a) => a.appId == appId);

  // -- draft -----------------------------------------------------------------

  Future<void> saveDraft({
    required String templateId,
    required String name,
    required String accentHex,
    required Map<String, dynamic> values,
    String? editingAppId,
  }) async {
    _draft = <String, dynamic>{
      'templateId': templateId,
      'name': name,
      'accentHex': accentHex,
      'values': values,
      if (editingAppId != null) 'editingAppId': editingAppId,
      'savedAt': DateTime.now().toIso8601String(),
    };
    await _prefs.setString(kDraftStorageKey, jsonEncode(_draft));
    notifyListeners();
  }

  Future<void> clearDraft() async {
    _draft = null;
    await _prefs.remove(kDraftStorageKey);
    notifyListeners();
  }
}
