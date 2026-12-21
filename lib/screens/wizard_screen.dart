/// The 4-step Create/Edit wizard with dirty-exit guard and live preview.
///
/// Steps: 1) Template  2) Identity & Theme  3) Content (fieldsSchema form)
///        4) Preview & Save (live runtime preview + Reset State).
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/json_utils.dart';
import '../engine/runtime_engine.dart';
import '../models/models.dart';
import '../state/draft_controller.dart';
import '../templates/template_registry.dart';
import '../widgets/block_renderer.dart';
import '../widgets/mf_widgets.dart';

enum _WizardExit { saveDraft, discard, keepEditing }

class CreateWizardScreen extends StatefulWidget {
  const CreateWizardScreen({super.key});

  @override
  State<CreateWizardScreen> createState() => _CreateWizardScreenState();
}

class _CreateWizardScreenState extends State<CreateWizardScreen> {
  final TextEditingController _nameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _nameController.text = context.read<DraftController>().name;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<_WizardExit?> _askOnDirtyExit() {
    return showDialog<_WizardExit>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: kCardColor,
        title: const Text('Leave without saving?',
            style: TextStyle(color: Colors.white)),
        content: const Text(
          'Your answers are not in the library yet. You can save a draft to continue later, or discard everything.',
          style: TextStyle(color: kDimTextColor),
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(_WizardExit.keepEditing),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(_WizardExit.discard),
            child: const Text('Discard',
                style: TextStyle(color: Colors.redAccent)),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(_WizardExit.saveDraft),
            child: const Text('Save Draft'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = context.watch<DraftController>();
    final template = draft.template;
    final isLastStep = draft.step == 3;

    return PopScope(
      canPop: !draft.dirty,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final choice = await _askOnDirtyExit();
        if (!mounted) return;
        if (choice == _WizardExit.saveDraft) {
          await draft.saveDraft();
          if (mounted) Navigator.of(context).pop();
        } else if (choice == _WizardExit.discard) {
          await draft.discard();
          if (mounted) Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            template == null
                ? 'New Mini-App'
                : (draft.editingAppId == null
                    ? 'New: ${template.name}'
                    : 'Edit: ${template.name}'),
          ),
        ),
        body: Stepper(
          currentStep: draft.step,
          physics: const ClampingScrollPhysics(),
          onStepTapped: (index) => draft.setStep(index),
          onStepCancel: () {
            if (draft.step == 0) {
              Navigator.of(context).maybePop();
            } else {
              draft.setStep(draft.step - 1);
            }
          },
          onStepContinue: () {
            if (draft.step == 0 && draft.template == null) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Pick a template first.'),
                behavior: SnackBarBehavior.floating,
              ));
              return;
            }
            if (draft.step < 3) draft.setStep(draft.step + 1);
          },
          controlsBuilder: (_, controlsDetails) {
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                children: [
                  if (!isLastStep)
                    FilledButton(
                      onPressed: controlsDetails.onStepContinue,
                      child: const Text('Next'),
                    ),
                  if (!isLastStep && draft.step > 0)
                    TextButton(
                        onPressed: controlsDetails.onStepCancel,
                        child: const Text('Back')),
                  if (isLastStep) ...[
                    FilledButton.icon(
                      onPressed: () async {
                        final ok = await draft.save();
                        if (!mounted) return;
                        if (ok) {
                          Navigator.of(context).pop();
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'Could not save - check the required fields.'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Save Mini-App'),
                    ),
                    TextButton(
                        onPressed: controlsDetails.onStepCancel,
                        child: const Text('Back')),
                  ],
                ],
              ),
            );
          },
          steps: [
            Step(
              title: const Text('Template'),
              isActive: draft.step >= 0,
              state: draft.step > 0 ? StepState.complete : StepState.indexed,
              content: _TemplateStep(
                onNameChangedExternally: (suggested) =>
                    _nameController.text = suggested,
              ),
            ),
            Step(
              title: const Text('Identity & Theme'),
              isActive: draft.step >= 1,
              state: draft.step > 1 ? StepState.complete : StepState.indexed,
              content: _IdentityStep(nameController: _nameController),
            ),
            Step(
              title: const Text('Content'),
              isActive: draft.step >= 2,
              state: draft.step > 2 ? StepState.complete : StepState.indexed,
              content: template == null
                  ? const _HintText(
                      'Pick a template in step 1 to unlock content fields.')
                  : _FieldsStep(),
            ),
            Step(
              title: const Text('Preview & Save'),
              isActive: draft.step >= 3,
              state: StepState.indexed,
              content: const _PreviewStep(),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared small pieces
// ---------------------------------------------------------------------------

class _HintText extends StatelessWidget {
  const _HintText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
          fontSize: 12.5, height: 1.45, color: kDimTextColor),
    );
  }
}

InputDecoration _inputDecoration(String hint) => InputDecoration(
      hintText: hint,
      counterText: '',
      filled: true,
      fillColor: kCardColor,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kBorderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kAccentColor),
      ),
    );

Widget _fieldLabel(FieldSchema schema) {
  final mark = schema.required ? ' *' : '';
  return Text(
    '${schema.label}$mark',
    style: const TextStyle(
        fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
  );
}

String rowKeyOf(dynamic row, int index) {
  final map = asStringKeyedMap(row);
  final key = map['__k'];
  return key is String ? key : 'row_$index';
}

// ---------------------------------------------------------------------------
// Step 1: Template
// ---------------------------------------------------------------------------

class _TemplateStep extends StatelessWidget {
  const _TemplateStep({required this.onNameChangedExternally});

  final ValueChanged<String> onNameChangedExternally;

  @override
  Widget build(BuildContext context) {
    final draft = context.watch<DraftController>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _HintText(
            'Pick the template that fits what you want to build. You can switch anytime before saving.'),
        const SizedBox(height: 8),
        for (final template in kTemplates)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: MfTemplateCard(
              template: template,
              selected: draft.template?.templateId == template.templateId,
              onTap: () {
                draft.startNew(template);
                onNameChangedExternally(draft.name);
              },
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Step 2: Identity & Theme
// ---------------------------------------------------------------------------

class _IdentityStep extends StatelessWidget {
  const _IdentityStep({required this.nameController});

  final TextEditingController nameController;

  @override
  Widget build(BuildContext context) {
    final draft = context.watch<DraftController>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Mini-app name',
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: nameController,
          onChanged: draft.setName,
          maxLength: 40,
          decoration: _inputDecoration('e.g. My Link Hub'),
        ),
        const SizedBox(height: 20),
        const Text(
          'Accent color',
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final hex in kAccentPresets)
              _AccentSwatch(
                hex: hex,
                selected:
                    draft.accentHex.toUpperCase() == hex.toUpperCase(),
                onTap: () => draft.setAccent(hex),
              ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          onChanged: draft.setAccent,
          decoration: _inputDecoration('Custom hex, e.g. #00E5FF'),
        ),
      ],
    );
  }
}

class _AccentSwatch extends StatelessWidget {
  const _AccentSwatch({
    required this.hex,
    required this.selected,
    required this.onTap,
  });

  final String hex;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = parseAccent(hex);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? Colors.white : kBorderColor,
            width: selected ? 2.5 : 1,
          ),
        ),
        child: selected
            ? const Icon(Icons.check, color: Colors.black, size: 20)
            : null,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 3: Content (fieldsSchema-driven dynamic form)
// ---------------------------------------------------------------------------

class _FieldsStep extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final draft = context.watch<DraftController>();
    final template = draft.template;
    if (template == null) return const _HintText('Pick a template first.');
    final schemas = template.fieldsSchema;
    if (schemas.isEmpty) {
      return const _HintText(
          'This template has no extra options - continue to the preview.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _HintText(
            'These answers shape the mini-app content. Everything stays editable later.'),
        const SizedBox(height: 12),
        for (final schema in schemas) ...[
          _fieldFor(context, draft, schema),
          const SizedBox(height: 20),
        ],
      ],
    );
  }

  Widget _fieldFor(
      BuildContext context, DraftController draft, FieldSchema schema) {
    switch (schema.type) {
      case FieldType.text:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _fieldLabel(schema),
            const SizedBox(height: 6),
            TextFormField(
              key: ValueKey('field_${schema.key}'),
              initialValue: textOf(draft.values[schema.key]),
              onChanged: (value) => draft.setValue(schema.key, value),
              decoration: _inputDecoration(
                  schema.required ? 'Required' : 'Optional'),
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ],
        );
      case FieldType.boolean:
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: draft.values[schema.key] == true,
          onChanged: (value) => draft.setValue(schema.key, value),
          title: _fieldLabel(schema),
        );
      case FieldType.color:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _fieldLabel(schema),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final hex in kAccentPresets)
                  _AccentSwatch(
                    hex: hex,
                    selected: textOf(draft.values[schema.key])
                            .toUpperCase() ==
                        hex.toUpperCase(),
                    onTap: () => draft.setValue(schema.key, hex),
                  ),
              ],
            ),
          ],
        );
      case FieldType.list:
        return _ListField(schema: schema);
      case FieldType.unknown:
        return _HintText('Unsupported field: ${schema.key}');
    }
  }
}

class _ListField extends StatelessWidget {
  const _ListField({required this.schema});

  final FieldSchema schema;

  @override
  Widget build(BuildContext context) {
    final draft = context.watch<DraftController>();
    final rows = asList(draft.values[schema.key]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: _fieldLabel(schema)),
            IconButton(
              tooltip: 'Add item',
              icon: const Icon(Icons.add_circle_outline,
                  color: kAccentColor),
              onPressed: () => draft.addListItem(schema.key, schema.itemFields),
            ),
          ],
        ),
        for (var i = 0; i < rows.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _ListItemEditor(
              key: ValueKey(rowKeyOf(rows[i], i)),
              listKey: schema.key,
              index: i,
              item: asStringKeyedMap(rows[i]),
              itemFields: schema.itemFields,
              onFieldChange: (index, fieldKey, value) =>
                  draft.updateListItem(schema.key, index, fieldKey, value),
              onDelete: () =>
                  draft.removeListItem(schema.key, rowKeyOf(rows[i], i)),
            ),
          ),
        if (rows.isEmpty)
          const _HintText('No items yet - tap + to add the first one.'),
      ],
    );
  }
}

class _ListItemEditor extends StatefulWidget {
  const _ListItemEditor({
    super.key,
    required this.listKey,
    required this.index,
    required this.item,
    required this.itemFields,
    required this.onFieldChange,
    required this.onDelete,
  });

  final String listKey;
  final int index;
  final Map<String, dynamic> item;
  final List<FieldSchema> itemFields;
  final void Function(int index, String fieldKey, String value) onFieldChange;
  final VoidCallback onDelete;

  @override
  State<_ListItemEditor> createState() => _ListItemEditorState();
}

class _ListItemEditorState extends State<_ListItemEditor> {
  late final Map<String, TextEditingController> _controllers =
      <String, TextEditingController>{
    for (final field in widget.itemFields)
      field.key: TextEditingController(text: textOf(widget.item[field.key])),
  };

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kCardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kBorderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Item ${widget.index + 1}',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: kDimTextColor,
                      letterSpacing: 0.5),
                ),
              ),
              IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.delete_outline,
                    size: 20, color: Colors.redAccent),
                onPressed: widget.onDelete,
              ),
            ],
          ),
          for (final field in widget.itemFields) ...[
            TextField(
              controller: _controllers[field.key],
              onChanged: (value) =>
                  widget.onFieldChange(widget.index, field.key, value),
              decoration: _inputDecoration(field.label),
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 4: Preview & Save
// ---------------------------------------------------------------------------

class _PreviewStep extends StatefulWidget {
  const _PreviewStep();

  @override
  State<_PreviewStep> createState() => _PreviewStepState();
}

class _PreviewStepState extends State<_PreviewStep> {
  @override
  Widget build(BuildContext context) {
    final draft = context.watch<DraftController>();
    final package = draft.buildPreview();
    if (package == null) {
      return const _HintText(
          'Fill in the required fields to see a live preview here.');
    }
    return _PreviewPanel(package: package);
  }
}

class _PreviewPanel extends StatefulWidget {
  const _PreviewPanel({required this.package});

  final MiniAppPackage package;

  @override
  State<_PreviewPanel> createState() => _PreviewPanelState();
}

class _PreviewPanelState extends State<_PreviewPanel> {
  late MiniAppRuntimeEngine _engine =
      MiniAppRuntimeEngine(package: widget.package);

  @override
  void didUpdateWidget(_PreviewPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.package, widget.package)) {
      _engine.dispose();
      _engine = MiniAppRuntimeEngine(package: widget.package);
    }
  }

  @override
  void dispose() {
    _engine.dispose();
    super.dispose();
  }

  void _resetPreviewState() {
    setState(() {
      _engine.dispose();
      _engine = MiniAppRuntimeEngine(package: widget.package);
    });
  }

  @override
  Widget build(BuildContext context) {
    final package = widget.package;
    final runtimeTheme = buildRuntimeTheme(package.meta.theme);
    final screen = package.screen(package.resolvedEntryScreen);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Live preview',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: _resetPreviewState,
              icon: const Icon(Icons.restart_alt, size: 18),
              label: const Text('Reset State'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Container(
          height: 440,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kBorderColor),
          ),
          child: Theme(
            data: runtimeTheme,
            child: Material(
              color: runtimeTheme.scaffoldBackgroundColor,
              child: screen == null
                  ? const Center(child: Text('This package has no screens.'))
                  : BlockListView(engine: _engine, screen: screen),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => _showJson(context, package),
            icon: const Icon(Icons.data_object, size: 18),
            label: const Text('View JSON'),
          ),
        ),
      ],
    );
  }

  void _showJson(BuildContext context, MiniAppPackage package) {
    const encoder = JsonEncoder.withIndent('  ');
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: kCardColor,
        title: const Text('Package JSON',
            style: TextStyle(color: Colors.white)),
        content: SizedBox(
          width: 340,
          height: 380,
          child: SingleChildScrollView(
            child: Text(
              encoder.convert(package.toJson()),
              style: const TextStyle(
                fontSize: 11,
                height: 1.35,
                color: Colors.white,
                fontFamily: 'monospace',
                fontFamilyFallback: ['Courier New'],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
