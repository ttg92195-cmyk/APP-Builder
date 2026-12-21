# MiniAppForge

Build tiny apps inside an app. MiniAppForge lets you create, customize, preview, save, export and import **mini-apps** from ready-made templates - powered by a sandboxed, JSON-driven runtime instead of native code compilation.

> **မြန်မာလို အနှစ်ချုပ်** - MiniAppForge သည် template ၃ မျိုး (`Bio Link Hub`, `Cozy Menu`, `Daily Tracker`) မှ mini-app ငယ်များကို wizard ၄ ဆင့်ဖြင့် ဖန်တီးနိုင်သည့် Flutter app ဖြစ်ပါသည်။ APK ထုတ်ရန် အောက်ပါ **Build the APK** အပိုင်းကို ကြည့်ပါ။

## Why no in-app APK compilation?

Compiling an APK on-device would need the whole Android build toolchain and is not allowed by app-store policies. MiniAppForge instead uses:

- a **sandboxed JSON package** (`.mapp.json`) describing every screen, block and action,
- an **in-app Runtime Renderer** that interprets the package safely (no `eval`, no dynamic code, state deep-cloned, navigation capped, https-only links),
- an **export/import** mechanism so packages travel anywhere,
- and - in this repo - a **GitHub Actions workflow** that compiles a real APK for you in the cloud.

## Built-in templates

| Template id | Name | Demonstrates |
| --- | --- | --- |
| `link_hub_v1` | Bio Link Hub | `open_url` buttons, `copy_text`, list fields |
| `shop_menu_v1` | Cozy Menu | `card_list` + `inc_state` cart, navigation, `bind_text` |
| `checklist_v1` | Daily Tracker | `checklist_item` toggles, `reset_state`, progress chip |

## Project structure

```
lib/
  main.dart                  app entry point
  app.dart                   providers + dark-first theme
  core/
    constants.dart           dependency-free constants & limits
    json_utils.dart          safe-fallback JSON helpers (deep copy, coercion)
    app_theme.dart           shell theme + per-app runtime theme
  models/
    mini_app_package.dart    MiniAppPackage / Meta / Theme / Screen / Block / Action
    template_def.dart        TemplateDef / FieldSchema / IdentityInput
    migration.dart           package versioning (migratePackageJson)
    models.dart              barrel export
  templates/
    template_registry.dart   kTemplates + templateById
    link_hub_v1.dart         template 1
    shop_menu_v1.dart        template 2
    checklist_v1.dart        template 3
  engine/
    runtime_engine.dart      MiniAppRuntimeEngine (sandboxed actions & navigation)
  services/
    library_store.dart       SharedPreferences persistence (library + draft)
    import_export.dart       .mapp.json export / import
  state/
    draft_controller.dart    4-step wizard controller (draft, dirty guard)
  screens/
    home_screen.dart         My Mini-Apps + Templates gallery
    wizard_screen.dart       Create/Edit wizard (Stepper + live preview)
    player_screen.dart       Runtime player
    json_editor_screen.dart  raw JSON fallback editor
  widgets/
    block_renderer.dart      renders header/text/bind_text/button/checklist/card_list
    mf_widgets.dart          shared dark rounded cards
test/
  models_test.dart           pure model + template tests
  widget_test.dart           app boots and renders home
```

## The `.mapp.json` package format

```json
{
  "appId": "app_abc123",
  "version": 1,
  "meta": {
    "name": "Daily Tracker",
    "entryScreen": "home",
    "templateId": "checklist_v1",
    "theme": { "dark": true, "accentHex": "#00E5FF", "radius": 16.0 }
  },
  "state": { "done_0": false, "done_1": false },
  "screens": {
    "home": {
      "id": "home",
      "title": "Daily Tracker",
      "blocks": [
        { "type": "header", "value": "Daily Tracker" },
        { "type": "checklist_item", "value": "Read 10 pages", "bindKey": "done_1" },
        { "type": "button", "label": "Reset Day", "action": { "type": "reset_state" } }
      ]
    }
  }
}
```

### Block types

| type | fields | behaviour |
| --- | --- | --- |
| `header` | `value` | large title |
| `text` | `value` | body text |
| `bind_text` | `bindKey`, `prefix` | live text bound to state |
| `button` | `label`, `action` | dispatches an action |
| `checklist_item` | `value`, `bindKey` | tap toggles the boolean at `bindKey` |
| `card_list` | `bindKey`, `action?` | renders `state[bindKey]` items as cards (`title` / `subtitle`) |

### Action types

| type | fields | behaviour |
| --- | --- | --- |
| `navigate` | `target` | push a screen (stack capped at 20) |
| `inc_state` | `key`, `by` | `state[key] += by` |
| `set_state` | `key`, `value` | `state[key] = value` |
| `reset_state` | - | restore the pristine initial state |
| `copy_text` | `value` | copy text to clipboard |
| `open_url` | `target` | launch the URL - **https only** |

Unknown block / action types degrade to safe placeholders instead of crashing.

### Versioning & migration

`version` marks the schema generation. `migratePackageJson()` in `lib/models/migration.dart` runs a small chain per version:

1. Bump `kCurrentPackageVersion`.
2. Write `_migrateV1ToV2()` (pure map-to-map function).
3. Insert `if (version < 2) pkg = _migrateV1ToV2(pkg);` into the chain.

Old exports therefore keep loading forever.

## Build the APK

### Option A - GitHub Actions (recommended, nothing to install)

This repo ships `.github/workflows/android-debug-apk.yml`. Every push to `main` (or a manual **Run workflow** click) will:

1. set up Java 17 + Flutter stable,
2. run `flutter create --platforms=android .` to generate the Android platform files,
3. inject the INTERNET permission (needed by `open_url`),
4. run `flutter build apk --debug`,
5. upload the APK as an artifact named **miniappforge-debug-apk**.

Download it from the repo's **Actions** tab -> latest run -> **Artifacts**. First run takes roughly 10-15 minutes (Gradle + Flutter download); later runs are faster thanks to caching.

### Option B - build locally

```bash
# 1. Install Flutter SDK (https://docs.flutter.dev/get-started/install) + Android tooling
# 2. Unzip this project, then inside the project folder:
flutter create --platforms=android .   # generates the android/ folder
flutter pub get
flutter build apk --debug              # build/app/outputs/flutter-apk/app-debug.apk
```

For a shareable release build you must configure signing, then run `flutter build apk --release`.

## Add your own template (4th template guide)

1. Create `lib/templates/quiz_v1.dart` following the pattern of the existing templates:

```dart
final List<FieldSchema> _schema = <FieldSchema>[
  FieldSchema(key: 'question', label: 'Question', type: FieldType.text, required: true),
];

final TemplateDef quizTemplate = TemplateDef(
  templateId: 'quiz_v1',
  version: 1,
  name: 'Quick Quiz',
  description: 'Ask one question with a reveal button.',
  category: 'Fun',
  defaults: /* build an example package with your defaults */,
  fieldsSchema: _schema,
  build: _build,          // (IdentityInput, values) -> MiniAppPackage
  extractValues: _extract, // MiniAppPackage -> values (Edit prefill)
);
```

2. Register it:

```dart
// lib/templates/template_registry.dart
import 'quiz_v1.dart';
final List<TemplateDef> kTemplates = <TemplateDef>[linkHubTemplate, shopMenuTemplate, checklistTemplate, quizTemplate];
```

3. The wizard picks it up automatically - no other UI changes needed.

Tip: store the wizard answers in `meta.wizardValues` inside `build()` (like the built-in templates do) so `extractValues()` becomes a one-liner and Edit always prefills perfectly.

## Security model

- No `eval`, no dynamic code loading, no WebView code execution.
- Runtime state is a deep clone - playing never mutates the stored package.
- Navigation stack capped at 20 screens; unknown screens show a friendly fallback.
- `open_url` enforces `https://` and opens in the external browser.
- Imported packages are schema-migrated and parsed with safe fallbacks.

## Roadmap ideas

- More templates (quiz, habit grid, mini store with per-item counters)
- Per-item actions in `card_list`
- Export bundles of several mini-apps
- Optional signed release APK workflow (with secrets-based keystore)
