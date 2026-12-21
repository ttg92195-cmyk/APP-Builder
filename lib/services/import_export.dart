/// Export & import of `.mapp.json` packages.
///
/// Export writes a real file and hands it to the Android share sheet.
/// Import accepts a picked file or pasted JSON, migrates it, and stores it.
library;

import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/json_utils.dart';
import '../models/models.dart';
import 'library_store.dart';

enum ImportStatus { imported, cancelled, error }

class ImportResult {
  const ImportResult(this.status, [this.message]);

  final ImportStatus status;
  final String? message;
}

class ImportExportService {
  /// Pretty-prints a package for display / clipboard export.
  String packageToJson(MiniAppPackage package) =>
      const JsonEncoder.withIndent('  ').convert(package.toJson());

  /// Writes the package to a temp `.mapp.json` file and opens the share sheet.
  Future<void> exportToFile(MiniAppPackage package) async {
    final dir = await getTemporaryDirectory();
    final fileName =
        '${safeFileName(package.meta.name)}-${safeFileName(package.appId)}.mapp.json';
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(packageToJson(package));
    await Share.shareXFiles(
      <XFile>[XFile(file.path, mimeType: 'application/json')],
      text: '${package.meta.name} - MiniAppForge package',
    );
  }

  /// Opens the file picker and imports the chosen package.
  Future<ImportResult> importFromFile(LibraryStore store) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: <String>['json'],
      withData: true,
    );
    final picked = result?.files.single;
    if (picked == null) return const ImportResult(ImportStatus.cancelled);
    final raw = picked.bytes != null
        ? utf8.decode(picked.bytes!, allowMalformed: true)
        : await _readPath(picked.path);
    if (raw == null) {
      return const ImportResult(ImportStatus.error, 'Could not read that file.');
    }
    return importFromText(store, raw);
  }

  Future<String?> _readPath(String? path) async {
    if (path == null) return null;
    try {
      return await File(path).readAsString();
    } catch (_) {
      return null;
    }
  }

  /// Parses + migrates + stores raw package JSON. Returns a result object.
  Future<ImportResult> importFromText(LibraryStore store, String raw) async {
    final map = decodeJsonMap(raw);
    if (map == null) {
      return const ImportResult(ImportStatus.error, 'That file is not valid JSON.');
    }
    if (!map.containsKey('screens')) {
      return const ImportResult(
          ImportStatus.error, 'This JSON is not a mini-app package.');
    }
    final migrated = migratePackageJson(map);
    final package = MiniAppPackage.fromJson(migrated);
    if (store.appIdExists(package.appId)) {
      final renamed = MiniAppPackage(
        appId: newAppId(),
        version: package.version,
        meta: package.meta,
        state: package.state,
        screens: package.screens,
      );
      await store.addApp(renamed);
    } else {
      await store.addApp(package);
    }
    return ImportResult(ImportStatus.imported, package.meta.name);
  }
}
