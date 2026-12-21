/// Raw JSON editor fallback for packages without a known template.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/json_utils.dart';
import '../models/models.dart';
import '../services/library_store.dart';

class JsonEditorScreen extends StatefulWidget {
  const JsonEditorScreen({super.key, required this.package});

  final MiniAppPackage package;

  @override
  State<JsonEditorScreen> createState() => _JsonEditorScreenState();
}

class _JsonEditorScreenState extends State<JsonEditorScreen> {
  late final TextEditingController _controller = TextEditingController(
    text: const JsonEncoder.withIndent('  ').convert(widget.package.toJson()),
  );

  Future<void> _save() async {
    final map = decodeJsonMap(_controller.text);
    if (map == null) {
      _snack('That is not valid JSON.');
      return;
    }
    try {
      final migrated = migratePackageJson(map);
      final parsed =
          MiniAppPackage.fromJson(migrated).withAppId(widget.package.appId);
      await context.read<LibraryStore>().updateApp(parsed);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (error) {
      _snack('Could not save: $error');
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFFB3261E),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('JSON Editor'),
        actions: [
          IconButton(
            tooltip: 'Save',
            icon: const Icon(Icons.save_outlined),
            onPressed: _save,
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _controller,
            maxLines: null,
            expands: true,
            keyboardType: TextInputType.multiline,
            style: const TextStyle(
                fontSize: 12.5, height: 1.4, color: Colors.white),
            decoration: const InputDecoration(
              border: InputBorder.none,
              hintText: 'Paste or edit the .mapp.json content here...',
            ),
          ),
        ),
      ),
    );
  }
}
