/// `shop_menu_v1` - Cozy Menu: tap items to fill a cart, then review it.
library;

import '../core/constants.dart';
import '../core/json_utils.dart';
import '../models/models.dart';

final List<FieldSchema> _schema = <FieldSchema>[
  FieldSchema(
    key: 'welcome',
    label: 'Welcome text',
    type: FieldType.text,
    defaultValue: 'Fresh drinks & snacks, made with love.',
  ),
  FieldSchema(
    key: 'currency',
    label: 'Currency label',
    type: FieldType.text,
    defaultValue: 'Ks',
  ),
  FieldSchema(
    key: 'items',
    label: 'Menu items',
    type: FieldType.list,
    required: true,
    itemFields: const <FieldSchema>[
      FieldSchema(key: 'title', label: 'Item name', type: FieldType.text, required: true),
      FieldSchema(key: 'price', label: 'Price', type: FieldType.text, required: true),
    ],
    defaultValue: <Map<String, dynamic>>[
      {'title': 'Cafe Latte', 'price': '2500'},
      {'title': 'Yuzu Iced Tea', 'price': '2200'},
      {'title': 'Butter Croissant', 'price': '1800'},
    ],
  ),
];

Map<String, dynamic> _defaultValues() => <String, dynamic>{
      for (final f in _schema) f.key: deepCopyJson(f.defaultValue),
    };

List<Map<String, String>> _cleanItems(dynamic raw, String currency) {
  final out = <Map<String, String>>[];
  for (final entry in asList(raw)) {
    final item = asStringKeyedMap(entry);
    final title = nonBlank(textOf(item['title']).trim(), 'Item');
    final price = textOf(item['price']).trim();
    final subtitle = price.isEmpty ? currency : '$price $currency';
    out.add({'title': title, 'subtitle': subtitle});
  }
  return out;
}

MiniAppPackage _build(IdentityInput identity, Map<String, dynamic> values) {
  final name = nonBlank(identity.name, 'Cozy Menu');
  final welcome =
      nonBlank(textOf(values['welcome']).trim(), 'Fresh drinks & snacks, made with love.');
  final currency = nonBlank(textOf(values['currency']).trim(), 'Ks');
  final items = _cleanItems(values['items'], currency);

  final menu = <Map<String, dynamic>>[
    for (final item in items) {'title': item['title'], 'subtitle': item['subtitle']},
  ];

  return MiniAppPackage(
    appId: newAppId(),
    version: kCurrentPackageVersion,
    meta: MiniAppMeta(
      name: name,
      entryScreen: 'home',
      templateId: 'shop_menu_v1',
      theme: MiniAppTheme(
        dark: true,
        accentHex: normalizeHexColor(identity.accentHex, kDefaultAccentHex),
        radius: kDefaultRadius,
      ),
      wizardValues: asStringKeyedMap(deepCopyJson(values)),
    ),
    state: <String, dynamic>{
      'cartCount': 0,
      'menu': menu,
    },
    screens: <String, ScreenDef>{
      'home': ScreenDef(id: 'home', title: name, blocks: <BlockDef>[
        BlockDef(type: BlockType.header, value: name),
        BlockDef(type: BlockType.text, value: welcome),
        BlockDef(type: BlockType.text, value: 'Tap an item to add it to your cart.'),
        BlockDef(
          type: BlockType.cardList,
          bindKey: 'menu',
          action: ActionDef(type: ActionType.incState, key: 'cartCount', by: 1),
        ),
        BlockDef(
          type: BlockType.button,
          label: 'Go to Cart',
          action: ActionDef(type: ActionType.navigate, target: 'cart'),
        ),
      ]),
      'cart': ScreenDef(id: 'cart', title: 'Your Cart', blocks: <BlockDef>[
        BlockDef(type: BlockType.header, value: 'Your Cart'),
        BlockDef(
          type: BlockType.bindText,
          bindKey: 'cartCount',
          prefix: 'Items in cart: ',
        ),
        BlockDef(type: BlockType.text, value: 'Tap items on the menu to add more.'),
        BlockDef(
          type: BlockType.button,
          label: 'Clear Cart',
          action: ActionDef(type: ActionType.setState, key: 'cartCount', value: 0),
        ),
        BlockDef(
          type: BlockType.button,
          label: 'Back to Menu',
          action: ActionDef(type: ActionType.navigate, target: 'home'),
        ),
      ]),
    },
  );
}

Map<String, dynamic> _extract(MiniAppPackage package) {
  final saved = package.meta.wizardValues;
  if (saved != null && saved.containsKey('items')) {
    return asStringKeyedMap(deepCopyJson(saved));
  }
  return <String, dynamic>{
    'welcome': 'Fresh drinks & snacks, made with love.',
    'currency': 'Ks',
    'items': <Map<String, dynamic>>[],
  };
}

final TemplateDef shopMenuTemplate = TemplateDef(
  templateId: 'shop_menu_v1',
  version: 1,
  name: 'Cozy Menu',
  description: 'A small shop menu where tapping items fills a cart you can review.',
  category: 'Shop',
  defaults: _build(
      const IdentityInput(name: 'Cozy Menu', accentHex: kDefaultAccentHex),
      _defaultValues()),
  fieldsSchema: _schema,
  build: _build,
  extractValues: _extract,
);
