/// Home: the mini-app library + template gallery.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../models/models.dart';
import '../services/import_export.dart';
import '../services/library_store.dart';
import '../state/draft_controller.dart';
import '../templates/template_registry.dart';
import '../widgets/mf_widgets.dart';
import 'json_editor_screen.dart';
import 'player_screen.dart';
import 'wizard_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final service = context.read<ImportExportService>();
    final drafts = context.watch<DraftController>();
    final hasSavedDraft = drafts.template != null && drafts.dirty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('MiniAppForge'),
        actions: [
          IconButton(
            tooltip: 'Import .mapp.json',
            icon: const Icon(Icons.file_open_outlined),
            onPressed: () => _import(context, service, store),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          MfSectionHeader(
            title: 'MY MINI-APPS',
            trailing: '${store.apps.length}',
          ),
          if (store.apps.isEmpty)
            const MfEmptyState(
              icon: Icons.apps_outlined,
              title: 'No mini-apps yet',
              subtitle:
                  'Pick a template below, answer a few questions, and your first mini-app is ready in under a minute.',
            )
          else
            for (final app in store.apps)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: MfAppCard(
                  app: app,
                  subtitle: _subtitleFor(app),
                  onPlay: () => _play(context, app),
                  onEdit: () => _edit(context, app),
                  onDuplicate: () => store.duplicateApp(app.appId),
                  onExport: () => _exportSheet(context, service, app),
                  onDelete: () => _confirmDelete(context, store, app),
                ),
              ),
          if (hasSavedDraft)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 4),
              child: MfCard(
                onTap: () => _openWizard(context),
                child: Row(
                  children: [
                    const Icon(Icons.history, color: kAccentColor, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Draft in progress: ${drafts.template?.name ?? ''} - tap to continue',
                        style: const TextStyle(
                            fontSize: 12.5, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const MfSectionHeader(title: 'TEMPLATES'),
          for (final template in kTemplates)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: MfTemplateCard(
                template: template,
                selected: false,
                onTap: () {
                  context.read<DraftController>().startNew(template);
                  _openWizard(context);
                },
              ),
            ),
          const SizedBox(height: 8),
          const Text(
            'Mini-apps are portable .mapp.json packages - export, share and import them anywhere. Nothing you build can harm your device: the runtime sandbox has no eval, no native code, https-only links.',
            style: TextStyle(
                fontSize: 11.5, height: 1.5, color: kDimTextColor),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  String _subtitleFor(MiniAppPackage app) {
    final template = templateById(app.meta.templateId ?? '');
    final origin = template == null ? 'Custom app' : template.name;
    final count = app.screens.length;
    return '$origin - v${app.version} - $count screen${count == 1 ? '' : 's'}';
  }

  void _openWizard(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const CreateWizardScreen()));
  }

  void _play(BuildContext context, MiniAppPackage app) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => PlayerScreen(package: app)));
  }

  void _edit(BuildContext context, MiniAppPackage app) {
    final template = templateById(app.meta.templateId ?? '');
    if (template == null) {
      Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => JsonEditorScreen(package: app)));
      return;
    }
    context.read<DraftController>().startEdit(app);
    _openWizard(context);
  }

  Future<void> _import(
      BuildContext context, ImportExportService service, LibraryStore store) async {
    final result = await service.importFromFile(store);
    if (!context.mounted) return;
    if (result.status == ImportStatus.imported) {
      _snack(context, 'Imported "${result.message}"');
    } else if (result.status == ImportStatus.error) {
      _snack(context, result.message ?? 'Import failed.', error: true);
    }
  }

  void _exportSheet(
      BuildContext context, ImportExportService service, MiniAppPackage app) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kCardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.ios_share, color: kAccentColor),
                title: const Text('Share .mapp.json file',
                    style: TextStyle(color: Colors.white)),
                subtitle: const Text(
                    'Send the package to any chat or cloud drive',
                    style: TextStyle(fontSize: 12, color: kDimTextColor)),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  service.exportToFile(app);
                },
              ),
              ListTile(
                leading: const Icon(Icons.copy_rounded, color: kAccentColor),
                title: const Text('Copy JSON to clipboard',
                    style: TextStyle(color: Colors.white)),
                subtitle: const Text('Paste the package anywhere as text',
                    style: TextStyle(fontSize: 12, color: kDimTextColor)),
                onTap: () {
                  Clipboard.setData(
                      ClipboardData(text: service.packageToJson(app)));
                  Navigator.of(sheetContext).pop();
                  _snack(context, 'JSON copied to clipboard.');
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, LibraryStore store, MiniAppPackage app) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: kCardColor,
        title: const Text('Delete mini-app?',
            style: TextStyle(color: Colors.white)),
        content: Text(
          '"${app.meta.name}" will be removed from your library. Exported copies are not affected.',
          style: const TextStyle(color: kDimTextColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await store.deleteApp(app.appId);
    }
  }

  void _snack(BuildContext context, String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? const Color(0xFFB3261E) : null,
      ),
    );
  }
}
