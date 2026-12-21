/// The wizard controller: template -> identity -> content -> preview.
///
/// One draft at a time; "Save Draft" persists it so users can come back.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/constants.dart';
import '../core/json_utils.dart';
import '../models/models.dart';
import '../services/library_store.dart';
import '../templates/template_registry.dart';

class DraftController extends ChangeNotifier {
  DraftController({required this.store}) {
    _restoreSavedDraft();
  }

  final LibraryStore store;
  final math.Random _rand = math.Random();

  int step = 0;
  TemplateDef? template;
  String name = '';
  String accentHex = kDefaultAccentHex;
  Map<String, dynamic> values = <String, dynamic>{};
  String? editingAppId;
  bool dirty = false;

  MiniAppPackage? _cachedPreview;
  String? _cachedPreviewJson;

  bool get hasDraftContent =>
      dirty || name.trim().isNotEmpty || values.isNotEmpty;

  // -- lifecycle --------------------------------------------------------------

  /// Starts a fresh draft from a template (Create flow).
  void startNew(TemplateDef t) {
    template = t;
    editingAppId = null;
    name = t.name;
    accentHex = kDefaultAccentHex;
    values = <String, dynamic>{
      for (final f in t.fieldsSchema)
        f.key:
            f.defaultValue == null ? _emptyFor(f.type) : deepCopyJson(f.defaultValue),
    };
    _normalizeValues();
    step = 0;
    dirty = false;
    _invalidatePreview();
    notifyListeners();
  }

  /// Prefills the draft from an existing app (Edit flow).
  void startEdit(MiniAppPackage app) {
    final t = templateById(app.meta.templateId ?? '');
    if (t == null) return;
    template = t;
    editingAppId = app.appId;
    name = app.meta.name;
    accentHex = normalizeHexColor(app.meta.theme.accentHex, kDefaultAccentHex);
    values = asStringKeyedMap(deepCopyJson(t.extractValues(app)));
    _normalizeValues();
    step = 0;
    dirty = false;
    _invalidatePreview();
    notifyListeners();
  }

  /// Discards everything and clears the persisted draft.
  Future<void> discard() async {
    template = null;
    editingAppId = null;
    name = '';
    accentHex = kDefaultAccentHex;
    values = <String, dynamic>{};
    step = 0;
    dirty = false;
    _invalidatePreview();
    await store.clearDraft();
    notifyListeners();
  }

  dynamic _emptyFor(FieldType type) {
    if (type == FieldType.list) return <Map<String, dynamic>>[];
    if (type == FieldType.boolean) return false;
    return '';
  }

  /// Ensures values match the schema shape and every list row has a stable key.
  void _normalizeValues() {
    final t = template;
    if (t == null) return;
    for (final f in t.fieldsSchema) {
      if (f.type == FieldType.list) {
        final raw = values[f.key];
        final rows = <Map<String, dynamic>>[];
        if (raw is List) {
          for (final entry in raw) {
            rows.add(asStringKeyedMap(deepCopyJson(entry)));
          }
        }
        for (final row in rows) {
          row.putIfAbsent('__k', _genKey);
        }
        values[f.key] = rows;
      } else if (!values.containsKey(f.key) || values[f.key] == null) {
        values[f.key] = f.defaultValue == null
            ? _emptyFor(f.type)
            : deepCopyJson(f.defaultValue);
      }
    }
  }

  String _genKey() =>
      'k${DateTime.now().microsecondsSinceEpoch}_${_rand.nextInt(9999)}';

  // -- mutation ----------------------------------------------------------------

  void setStep(int value) {
    step = value;
    notifyListeners();
  }

  void setName(String value) {
    name = value;
    dirty = true;
    notifyListeners();
  }

  void setAccent(String value) {
    accentHex = value;
    dirty = true;
    notifyListeners();
  }

  void setValue(String key, dynamic value) {
    values[key] = value;
    dirty = true;
    _invalidatePreview();
    notifyListeners();
  }

  void addListItem(String key, List<FieldSchema> itemFields) {
    final rows = _rows(key);
    final row = <String, dynamic>{
      for (final f in itemFields) f.key: '',
    };
    row['__k'] = _genKey();
    rows.add(row);
    values[key] = rows;
    dirty = true;
    _invalidatePreview();
    notifyListeners();
  }

  void removeListItem(String key, String rowKey) {
    final rows = _rows(key);
    rows.removeWhere((row) => row['__k'] == rowKey);
    values[key] = rows;
    dirty = true;
    _invalidatePreview();
    notifyListeners();
  }

  void updateListItem(String key, int index, String fieldKey, String value) {
    final rows = _rows(key);
    if (index < 0 || index >= rows.length) return;
    rows[index][fieldKey] = value;
    dirty = true;
    _invalidatePreview();
    notifyListeners();
  }

  List<Map<String, dynamic>> _rows(String key) {
    final raw = values[key];
    if (raw is List) {
      return <Map<String, dynamic>>[
        for (final row in raw) asStringKeyedMap(row),
      ];
    }
    return <Map<String, dynamic>>[];
  }

  // -- derived -----------------------------------------------------------------

  String get finalName {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return template?.name ?? 'Untitled App';
  }

  /// Builds (and caches) the package for the current answers.
  MiniAppPackage? buildPreview() {
    final t = template;
    if (t == null) return null;
    try {
      final pkg =
          t.build(IdentityInput(name: finalName, accentHex: accentHex), values);
      final json = jsonEncode(pkg.toJson());
      if (_cachedPreview == null || _cachedPreviewJson != json) {
        _cachedPreview = pkg;
        _cachedPreviewJson = json;
      }
      return _cachedPreview;
    } catch (_) {
      return null;
    }
  }

  void _invalidatePreview() {
    _cachedPreview = null;
    _cachedPreviewJson = null;
  }

  // -- persistence ---------------------------------------------------------------

  /// Saves the current answers as the persisted draft.
  Future<void> saveDraft() async {
    final t = template;
    if (t == null) return;
    await store.saveDraft(
      templateId: t.templateId,
      name: name,
      accentHex: accentHex,
      values: values,
      editingAppId: editingAppId,
    );
    dirty = false;
    notifyListeners();
  }

  /// Commits the draft into the library. Returns false on validation issues.
  Future<bool> save() async {
    final pkg = buildPreview();
    if (pkg == null) return false;
    if (editingAppId != null) {
      MiniAppPackage? existing;
      for (final app in store.apps) {
        if (app.appId == editingAppId) existing = app;
      }
      if (existing != null) {
        await store.updateApp(pkg.withAppId(existing.appId));
      } else {
        await store.addApp(pkg);
      }
    } else {
      await store.addApp(pkg);
    }
    await store.clearDraft();
    template = null;
    editingAppId = null;
    name = '';
    values = <String, dynamic>{};
    step = 0;
    dirty = false;
    _invalidatePreview();
    notifyListeners();
    return true;
  }

  void _restoreSavedDraft() {
    final raw = store.savedDraft;
    if (raw == null) return;
    final t = templateById(textOf(raw['templateId']));
    if (t == null) {
      // Unknown template (e.g. registry changed) - drop the stale draft.
      store.clearDraft();
      return;
    }
    template = t;
    editingAppId =
        raw['editingAppId'] is String ? raw['editingAppId'] as String : null;
    name = textOf(raw['name']);
    accentHex = normalizeHexColor(textOf(raw['accentHex']), kDefaultAccentHex);
    values = asStringKeyedMap(deepCopyJson(raw['values']));
    _normalizeValues();
    step = 0;
    dirty = true;
  }
}
