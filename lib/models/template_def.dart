/// Template definitions and the dynamic form schema used by the Create Wizard.
library;

import '../core/json_utils.dart';
import 'mini_app_package.dart';

enum FieldType { text, color, boolean, list, unknown }

/// Identity answers collected in wizard step 2.
class IdentityInput {
  const IdentityInput({required this.name, required this.accentHex});

  final String name;
  final String accentHex;
}

class FieldSchema {
  const FieldSchema({
    required this.key,
    required this.label,
    required this.type,
    this.required = false,
    this.defaultValue,
    this.itemFields = const <FieldSchema>[],
  });

  final String key;
  final String label;
  final FieldType type;
  final bool required;
  final dynamic defaultValue;

  /// For [FieldType.list]: the schema of one list item.
  final List<FieldSchema> itemFields;

  factory FieldSchema.fromJson(dynamic raw) {
    final map = asStringKeyedMap(raw);
    final items = <FieldSchema>[];
    for (final f in asList(map['itemFields'])) {
      items.add(FieldSchema.fromJson(f));
    }
    return FieldSchema(
      key: nonBlank(safeString(map['key']), 'field'),
      label: nonBlank(safeString(map['label']), 'Field'),
      type: fieldTypeFromName(safeString(map['type'])),
      required: boolOr(map['required']),
      defaultValue: deepCopyJson(map['defaultValue']),
      itemFields: items,
    );
  }
}

FieldType fieldTypeFromName(String? name) {
  switch (name) {
    case 'text':
      return FieldType.text;
    case 'color':
      return FieldType.color;
    case 'bool':
    case 'boolean':
      return FieldType.boolean;
    case 'list':
      return FieldType.list;
    default:
      return FieldType.unknown;
  }
}

/// A reusable mini-app blueprint: defaults + form schema + build functions.
class TemplateDef {
  const TemplateDef({
    required this.templateId,
    required this.version,
    required this.name,
    required this.description,
    required this.category,
    required this.defaults,
    required this.fieldsSchema,
    required this.build,
    required this.extractValues,
  });

  final String templateId;
  final int version;
  final String name;
  final String description;
  final String category;

  /// A ready-made example package. Never mutate it - always deep copy.
  final MiniAppPackage defaults;

  /// Dynamic form shown in wizard step 3.
  final List<FieldSchema> fieldsSchema;

  /// Builds a fresh package from the wizard answers.
  final MiniAppPackage Function(IdentityInput identity, Map<String, dynamic> values)
      build;

  /// Inverse of [build]: extracts answers back out of a package (Edit prefill).
  final Map<String, dynamic> Function(MiniAppPackage package) extractValues;
}
