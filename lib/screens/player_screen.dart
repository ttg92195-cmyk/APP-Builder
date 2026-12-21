/// Runtime player: renders a package through the sandboxed engine.
library;

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../engine/runtime_engine.dart';
import '../models/models.dart';
import '../widgets/block_renderer.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.package});

  final MiniAppPackage package;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late MiniAppRuntimeEngine _engine =
      MiniAppRuntimeEngine(package: widget.package);

  @override
  void initState() {
    super.initState();
    _engine.addListener(_onEngineChanged);
  }

  @override
  void dispose() {
    _engine.removeListener(_onEngineChanged);
    _engine.dispose();
    super.dispose();
  }

  void _onEngineChanged() {
    final message = _engine.message;
    if (message != null) {
      _engine.clearMessage(notify: false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message.text),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          backgroundColor:
              message.tone == RuntimeTone.error ? const Color(0xFFB3261E) : null,
        ),
      );
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final runtimeTheme = buildRuntimeTheme(widget.package.meta.theme);
    return Theme(
      data: runtimeTheme,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.package.meta.name,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          actions: [
            if (_engine.navigationStack.length > 1)
              IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                onPressed: () => _engine.goBack(),
              ),
            IconButton(
              tooltip: 'Reset state',
              icon: const Icon(Icons.restart_alt),
              onPressed: () => _engine.resetState(),
            ),
          ],
        ),
        body: SafeArea(
          child: _engine.currentScreen == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.error_outline,
                          size: 40,
                          color: runtimeTheme.colorScheme.onSurfaceVariant),
                      const SizedBox(height: 12),
                      Text(
                        'This screen does not exist in the package.',
                        style: TextStyle(
                            color: runtimeTheme.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => _engine.resetState(),
                        child: const Text('Go to start'),
                      ),
                    ],
                  ),
                )
              : BlockListView(engine: _engine, screen: _engine.currentScreen!),
        ),
      ),
    );
  }
}
