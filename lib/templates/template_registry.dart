/// The template registry: every built-in blueprint, plus lookup helpers.
///
/// To add a 4th template (full guide in README):
///   1. Create `lib/templates/your_template_v1.dart` with a top-level
///      `final TemplateDef yourTemplate`.
///   2. Import it here and append it to [kTemplates].
library;

import '../models/models.dart';
import 'checklist_v1.dart';
import 'link_hub_v1.dart';
import 'shop_menu_v1.dart';

final List<TemplateDef> kTemplates = <TemplateDef>[
  linkHubTemplate,
  shopMenuTemplate,
  checklistTemplate,
];

/// Finds a template by id, or null when unknown.
TemplateDef? templateById(String id) {
  for (final t in kTemplates) {
    if (t.templateId == id) return t;
  }
  return null;
}
