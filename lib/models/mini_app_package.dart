/// Data models for the portable `.mapp.json` mini-app package.
///
/// All models parse defensively (safe fallbacks) so a slightly broken
/// package never crashes the runtime renderer.
library;

import '../core/json_utils.dart';

// ---------------------------------------------------------------------------
// Theme & meta
// ---------------------------------------------------------------------------

class MiniAppTheme {
  const MiniAppTheme({
    required this.dark,
    required this.accentHex,
    required this.radius,
  });

  final bool dark;
  final String accentHex;
  final double radius;

  factory MiniAppTheme.fromJson(dynamic raw) {
    final map = asStringKeyedMap(raw);
    return MiniAppTheme(
      dark: boolOr(map['dark'], true),
      accentHex: normalizeHexColor(textOf(map['accentHex']), '#00E5FF'),
      radius: toNum(map['radius'], 16).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'dark': dark,
        'accentHex': accentHex,
        'radius': radius,
      };

  MiniAppTheme copyWith({bool? dark, String? accentHex, double? radius}) =>
      MiniAppTheme(
        dark: dark ?? this.dark,
        accentHex: accentHex ?? this.accentHex,
        radius: radius ?? this.radius,
      );
}

class MiniAppMeta {
  const MiniAppMeta({
    required this.name,
    required this.entryScreen,
    required this.theme,
    this.templateId,
    this.wizardValues,
  });

  final String name;
  final String entryScreen;
  final MiniAppTheme theme;

  /// Optional: template this app was created from. Extra field - the runtime
  /// ignores it, safe-fallback parsing keeps older packages loading.
  final String? templateId;

  /// Optional: the last wizard answers, used to prefill the Edit flow.
  final Map<String, dynamic>? wizardValues;

  factory MiniAppMeta.fromJson(dynamic raw) {
    final map = asStringKeyedMap(raw);
    final wizard = map['wizardValues'];
    return MiniAppMeta(
      name: nonBlank(safeString(map['name']), 'Untitled App'),
      entryScreen: nonBlank(safeString(map['entryScreen']), 'home'),
      theme: MiniAppTheme.fromJson(map['theme']),
      templateId: safeString(map['templateId']),
      wizardValues: wizard == null ? null : asStringKeyedMap(deepCopyJson(wizard)),
    );
  }

  Map<String, dynamic> toJson() {
    final out = <String, dynamic>{
      'name': name,
      'entryScreen': entryScreen,
      'theme': theme.toJson(),
    };
    if (templateId != null) out['templateId'] = templateId;
    if (wizardValues != null) out['wizardValues'] = wizardValues;
    return out;
  }
}

// ---------------------------------------------------------------------------
// Actions
// ---------------------------------------------------------------------------

enum ActionType {
  navigate,
  incState,
  setState,
  resetState,
  copyText,
  openUrl,
  unknown,
}

class ActionDef {
  const ActionDef({
    required this.type,
    this.target,
    this.key,
    this.by = 1,
    this.value,
  });

  final ActionType type;

  /// navigate / open_url destination.
  final String? target;

  /// State key for inc_state / set_state.
  final String? key;

  /// Amount added by inc_state.
  final num by;

  /// Value written by set_state / text copied by copy_text.
  final dynamic value;

  factory ActionDef.fromJson(dynamic raw) {
    final map = asStringKeyedMap(raw);
    switch (safeString(map['type'])) {
      case 'navigate':
        return ActionDef(
            type: ActionType.navigate, target: safeString(map['target']));
      case 'inc_state':
        return ActionDef(
          type: ActionType.incState,
          key: safeString(map['key']),
          by: safeNum(map['by']) ?? 1,
        );
      case 'set_state':
        return ActionDef(
          type: ActionType.setState,
          key: safeString(map['key']),
          value: deepCopyJson(map['value']),
        );
      case 'reset_state':
        return const ActionDef(type: ActionType.resetState);
      case 'copy_text':
        return ActionDef(type: ActionType.copyText, value: deepCopyJson(map['value']));
      case 'open_url':
        return ActionDef(
            type: ActionType.openUrl, target: safeString(map['target']));
      default:
        return const ActionDef(type: ActionType.unknown);
    }
  }

  Map<String, dynamic> toJson() {
    switch (type) {
      case ActionType.navigate:
        return {'type': 'navigate', 'target': target};
      case ActionType.incState:
        return {'type': 'inc_state', 'key': key, 'by': by};
      case ActionType.setState:
        return {'type': 'set_state', 'key': key, 'value': value};
      case ActionType.resetState:
        return {'type': 'reset_state'};
      case ActionType.copyText:
        return {'type': 'copy_text', 'value': value};
      case ActionType.openUrl:
        return {'type': 'open_url', 'target': target};
      case ActionType.unknown:
        return {'type': 'unknown'};
    }
  }
}

// ---------------------------------------------------------------------------
// Blocks & screens
// ---------------------------------------------------------------------------

enum BlockType {
  header,
  text,
  bindText,
  button,
  checklistItem,
  cardList,
  unknown,
}

class BlockDef {
  const BlockDef({
    required this.type,
    this.value,
    this.label,
    this.bindKey,
    this.prefix,
    this.action,
  });

  final BlockType type;

  /// Static text (header / text / checklist_item) or button fallback label.
  final String? value;

  /// Button label.
  final String? label;

  /// State key for bind_text / checklist_item / card_list.
  final String? bindKey;

  /// Text shown before the bound value in bind_text.
  final String? prefix;

  /// Action dispatched when the block is activated (tapped).
  final ActionDef? action;

  factory BlockDef.fromJson(dynamic raw) {
    final map = asStringKeyedMap(raw);
    final actionRaw = map['action'];
    ActionDef? parseAction() =>
        actionRaw == null ? null : ActionDef.fromJson(actionRaw);
    switch (safeString(map['type'])) {
      case 'header':
        return BlockDef(type: BlockType.header, value: safeString(map['value']));
      case 'text':
        return BlockDef(type: BlockType.text, value: safeString(map['value']));
      case 'bind_text':
        return BlockDef(
          type: BlockType.bindText,
          bindKey: safeString(map['bindKey']),
          prefix: safeString(map['prefix']),
        );
      case 'button':
        return BlockDef(
          type: BlockType.button,
          label: safeString(map['label']) ?? safeString(map['value']),
          action: parseAction(),
        );
      case 'checklist_item':
        return BlockDef(
          type: BlockType.checklistItem,
          value: safeString(map['value']),
          bindKey: safeString(map['bindKey']),
        );
      case 'card_list':
        return BlockDef(
          type: BlockType.cardList,
          bindKey: safeString(map['bindKey']),
          action: parseAction(),
        );
      default:
        return BlockDef(type: BlockType.unknown, value: safeString(map['value']));
    }
  }

  Map<String, dynamic> toJson() {
    switch (type) {
      case BlockType.header:
        return {'type': 'header', 'value': value};
      case BlockType.text:
        return {'type': 'text', 'value': value};
      case BlockType.bindText:
        return {'type': 'bind_text', 'bindKey': bindKey, 'prefix': prefix};
      case BlockType.button:
        return {
          'type': 'button',
          'label': label,
          if (action != null) 'action': action!.toJson(),
        };
      case BlockType.checklistItem:
        return {'type': 'checklist_item', 'value': value, 'bindKey': bindKey};
      case BlockType.cardList:
        return {
          'type': 'card_list',
          'bindKey': bindKey,
          if (action != null) 'action': action!.toJson(),
        };
      case BlockType.unknown:
        return {'type': 'unknown', 'value': value};
    }
  }
}

class ScreenDef {
  const ScreenDef({
    required this.id,
    required this.title,
    required this.blocks,
  });

  final String id;
  final String title;
  final List<BlockDef> blocks;

  factory ScreenDef.fromJson(dynamic raw) {
    final map = asStringKeyedMap(raw);
    final blocks = <BlockDef>[];
    for (final b in asList(map['blocks'])) {
      blocks.add(BlockDef.fromJson(b));
    }
    return ScreenDef(
      id: nonBlank(safeString(map['id']), 'screen'),
      title: nonBlank(safeString(map['title']), 'Screen'),
      blocks: blocks,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'blocks': <Map<String, dynamic>>[
          for (final b in blocks) b.toJson(),
        ],
      };
}

// ---------------------------------------------------------------------------
// Package root
// ---------------------------------------------------------------------------

class MiniAppPackage {
  const MiniAppPackage({
    required this.appId,
    required this.version,
    required this.meta,
    required this.state,
    required this.screens,
  });

  final String appId;
  final int version;
  final MiniAppMeta meta;
  final Map<String, dynamic> state;
  final Map<String, ScreenDef> screens;

  factory MiniAppPackage.fromJson(dynamic raw) {
    final map = asStringKeyedMap(raw);
    final screensRaw = asStringKeyedMap(map['screens']);
    final screens = <String, ScreenDef>{};
    screensRaw.forEach((key, value) {
      screens[key] = ScreenDef.fromJson(value);
    });
    return MiniAppPackage(
      appId: nonBlank(safeString(map['appId']), 'app_unknown'),
      version: toNum(map['version'], 1).toInt(),
      meta: MiniAppMeta.fromJson(map['meta']),
      state: asStringKeyedMap(deepCopyJson(map['state'])),
      screens: screens,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'appId': appId,
        'version': version,
        'meta': meta.toJson(),
        'state': state,
        'screens': <String, Map<String, dynamic>>{
          for (final e in screens.entries) e.key: e.value.toJson(),
        },
      };

  /// Structural deep copy (safe for duplicating apps).
  MiniAppPackage deepCopy() => MiniAppPackage.fromJson(deepCopyJson(toJson()));

  /// Same content under a different id, fully isolated from the original.
  MiniAppPackage withAppId(String newId) => MiniAppPackage(
        appId: newId,
        version: version,
        meta: meta,
        state: asStringKeyedMap(deepCopyJson(state)),
        screens: <String, ScreenDef>{
          for (final e in screens.entries)
            e.key: ScreenDef.fromJson(deepCopyJson(e.value.toJson())),
        },
      );

  ScreenDef? screen(String id) => screens[id];

  /// meta.entryScreen when it exists, else the first screen, else entryScreen.
  String get resolvedEntryScreen {
    if (screens.containsKey(meta.entryScreen)) return meta.entryScreen;
    if (screens.isNotEmpty) return screens.keys.first;
    return meta.entryScreen;
  }
}
