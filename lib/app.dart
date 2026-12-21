/// Root widget: providers + dark-first Material theme for the forge shell.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/app_theme.dart';
import 'core/constants.dart';
import 'screens/home_screen.dart';
import 'services/import_export.dart';
import 'services/library_store.dart';
import 'state/draft_controller.dart';

/// Shared import/export helper (stateless) used across screens.
final ImportExportService kImportExport = ImportExportService();

class MiniAppForgeApp extends StatelessWidget {
  const MiniAppForgeApp({super.key, required this.store});

  final LibraryStore store;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<LibraryStore>.value(value: store),
        Provider<ImportExportService>.value(value: kImportExport),
        ChangeNotifierProvider<DraftController>(create: (_) => DraftController(store: store)),
      ],
      child: MaterialApp(
        title: kAppTitle,
        debugShowCheckedModeBanner: false,
        theme: buildForgeTheme(),
        home: const HomeScreen(),
      ),
    );
  }
}
