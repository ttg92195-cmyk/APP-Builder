/// `checklist_v1` - Daily Tracker: tap tasks to mark them done, reset anytime.
library;

import '../core/constants.dart';
import '../core/json_utils.dart';
import '../models/models.dart';

final List<FieldSchema> _schema = <FieldSchema>[
  FieldSchema(
    key: 'dayLabel',
    label: 'Day label',
    type: FieldType.text,
    defaultValue: 'Today',
  ),
  FieldSchema(
    key: 'tasks',
    label: 'Tasks',
    type: FieldType.list,
    required: true,
    itemFields: const <FieldSchema>[
      FieldSchema(key: 'label', label: 'Task', type: FieldType.text, required: true),
    ],
    defaultValue: <Map<String, dynamic>>[
      {'label': 'Drink 2L water'},
      {'label': 'Read 10 pages'},
      {'label': 'Move your body'},
    ],
  ),
];

Map<String, dynamic> _defaultValues() => <String, dynamic>{
      for (final f in _schema) f.key: deepCopyJson(f.defaultValue),
    };

List<String> _cleanTasks(dynamic raw) {
  final out = <String>[];
  for (final entry in asList(raw)) {
    final item = asStringKeyedMap(entry);
    final label = textOf(item['label']).trim();
    if (label.isNotEmpty) out.add(label);
  }
  return out;
}

MiniAppPackage _build(IdentityInput identity, Map<String, dynamic> values) {
  final name = nonBlank(identity.name, 'Daily Tracker');
  final dayLabel = nonBlank(textOf(values['dayLabel']).trim(), 'Today');
  final tasks = _cleanTasks(values['tasks']);

  final state = <String, dynamic>{};
  final blocks = <BlockDef>[
    BlockDef(type: BlockType.header, value: name),
    BlockDef(type: BlockType.text, value: '$dayLabel - tap a task to mark it done.'),
  ];
  for (var i = 0; i < tasks.length; i++) {
    state['done_$i'] = false;
    blocks.add(BlockDef(
      type: BlockType.checklistItem,
      value: tasks[i],
      bindKey: 'done_$i',
    ));
  }
  if (tasks.isEmpty) {
    blocks.add(BlockDef(
        type: BlockType.text, value: 'No tasks yet - edit this mini-app to add some.'));
  }
  blocks.add(BlockDef(
    type: BlockType.button,
    label: 'Reset Day',
    action: const ActionDef(type: ActionType.resetState),
  ));

  return MiniAppPackage(
    appId: newAppId(),
    version: kCurrentPackageVersion,
    meta: MiniAppMeta(
      name: name,
      entryScreen: 'home',
      templateId: 'checklist_v1',
      theme: MiniAppTheme(
        dark: true,
        accentHex: normalizeHexColor(identity.accentHex, kDefaultAccentHex),
        radius: kDefaultRadius,
      ),
      wizardValues: asStringKeyedMap(deepCopyJson(values)),
    ),
    state: state,
    screens: <String, ScreenDef>{
      'home': ScreenDef(id: 'home', title: name, blocks: blocks),
    },
  );
}

Map<String, dynamic> _extract(MiniAppPackage package) {
  final saved = package.meta.wizardValues;
  if (saved != null && saved.containsKey('tasks')) {
    return asStringKeyedMap(deepCopyJson(saved));
  }
  final tasks = <Map<String, String>>[];
  final screen = package.screen(package.resolvedEntryScreen);
  if (screen != null) {
    for (final b in screen.blocks) {
      if (b.type == BlockType.checklistItem && (b.value ?? '').isNotEmpty) {
        tasks.add({'label': b.value!});
      }
    }
  }
  return <String, dynamic>{'dayLabel': 'Today', 'tasks': tasks};
}

final TemplateDef checklistTemplate = TemplateDef(
  templateId: 'checklist_v1',
  version: 1,
  name: 'Daily Tracker',
  description: 'A tap-to-complete daily checklist with a one-tap reset.',
  category: 'Productivity',
  defaults: _build(
      const IdentityInput(name: 'Daily Tracker', accentHex: kDefaultAccentHex),
      _defaultValues()),
  fieldsSchema: _schema,
  build: _build,
  extractValues: _extract,
);
