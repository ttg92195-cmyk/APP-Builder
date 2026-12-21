/// `link_hub_v1` - Bio Link Hub: a personal page of shareable links.
library;

import '../core/constants.dart';
import '../core/json_utils.dart';
import '../models/models.dart';

final List<FieldSchema> _schema = <FieldSchema>[
  FieldSchema(
    key: 'tagline',
    label: 'Tagline',
    type: FieldType.text,
    defaultValue: 'All my links in one place',
  ),
  FieldSchema(
    key: 'links',
    label: 'Links',
    type: FieldType.list,
    required: true,
    itemFields: const <FieldSchema>[
      FieldSchema(key: 'label', label: 'Button text', type: FieldType.text, required: true),
      FieldSchema(key: 'url', label: 'URL (https://...)', type: FieldType.text, required: true),
    ],
    defaultValue: <Map<String, dynamic>>[
      {'label': 'My Website', 'url': 'https://example.com'},
      {'label': 'GitHub', 'url': 'https://github.com'},
    ],
  ),
  FieldSchema(
    key: 'contactEmail',
    label: 'Contact email to copy (optional)',
    type: FieldType.text,
  ),
];

Map<String, dynamic> _defaultValues() => <String, dynamic>{
      for (final f in _schema) f.key: deepCopyJson(f.defaultValue),
    };

List<Map<String, String>> _cleanLinks(dynamic raw) {
  final out = <Map<String, String>>[];
  for (final entry in asList(raw)) {
    final item = asStringKeyedMap(entry);
    final label = nonBlank(textOf(item['label']).trim(), 'Link');
    var url = textOf(item['url']).trim();
    if (url.isEmpty) continue;
    if (url.startsWith('http://')) url = 'https://${url.substring(7)}';
    if (!url.startsWith('https://')) url = 'https://$url';
    out.add({'label': label, 'url': url});
  }
  return out;
}

MiniAppPackage _build(IdentityInput identity, Map<String, dynamic> values) {
  final name = nonBlank(identity.name, 'Bio Link Hub');
  final tagline =
      nonBlank(textOf(values['tagline']).trim(), 'All my links in one place');
  final links = _cleanLinks(values['links']);
  final email = textOf(values['contactEmail']).trim();

  final blocks = <BlockDef>[
    BlockDef(type: BlockType.header, value: name),
    BlockDef(type: BlockType.text, value: tagline),
  ];
  for (final link in links) {
    blocks.add(BlockDef(
      type: BlockType.button,
      label: link['label'],
      action: ActionDef(type: ActionType.openUrl, target: link['url']),
    ));
  }
  if (email.isNotEmpty) {
    blocks.add(BlockDef(
      type: BlockType.button,
      label: 'Copy contact email',
      action: ActionDef(type: ActionType.copyText, value: email),
    ));
  }
  if (links.isEmpty) {
    blocks.add(BlockDef(
        type: BlockType.text, value: 'No links yet - edit this mini-app to add some.'));
  }

  return MiniAppPackage(
    appId: newAppId(),
    version: kCurrentPackageVersion,
    meta: MiniAppMeta(
      name: name,
      entryScreen: 'home',
      templateId: 'link_hub_v1',
      theme: MiniAppTheme(
        dark: true,
        accentHex: normalizeHexColor(identity.accentHex, kDefaultAccentHex),
        radius: kDefaultRadius,
      ),
      wizardValues: asStringKeyedMap(deepCopyJson(values)),
    ),
    state: <String, dynamic>{},
    screens: <String, ScreenDef>{
      'home': ScreenDef(id: 'home', title: name, blocks: blocks),
    },
  );
}

Map<String, dynamic> _extract(MiniAppPackage package) {
  final saved = package.meta.wizardValues;
  if (saved != null && saved.containsKey('links')) {
    return asStringKeyedMap(deepCopyJson(saved));
  }
  // Fallback for hand-edited packages: rebuild answers from the blocks.
  final links = <Map<String, String>>[];
  String? email;
  String tagline = '';
  final screen = package.screen(package.resolvedEntryScreen);
  if (screen != null) {
    for (final b in screen.blocks) {
      if (b.type == BlockType.text && tagline.isEmpty) tagline = b.value ?? '';
      if (b.type == BlockType.button && b.action != null) {
        final action = b.action!;
        if (action.type == ActionType.openUrl && (action.target ?? '').isNotEmpty) {
          links.add({'label': b.label ?? action.target ?? 'Link', 'url': action.target!});
        }
        if (action.type == ActionType.copyText) {
          email = action.value?.toString();
        }
      }
    }
  }
  return <String, dynamic>{
    'tagline': tagline,
    'links': links,
    'contactEmail': email ?? '',
  };
}

final TemplateDef linkHubTemplate = TemplateDef(
  templateId: 'link_hub_v1',
  version: 1,
  name: 'Bio Link Hub',
  description: 'A personal hub with every important link behind one shareable page.',
  category: 'Social',
  defaults: _build(
      const IdentityInput(name: 'Bio Link Hub', accentHex: kDefaultAccentHex),
      _defaultValues()),
  fieldsSchema: _schema,
  build: _build,
  extractValues: _extract,
);
