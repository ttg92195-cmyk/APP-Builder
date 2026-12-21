/// Renders a screen's blocks for the runtime player and the live preview.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/json_utils.dart';
import '../engine/runtime_engine.dart';
import '../models/models.dart';

/// Human-readable rendering of a bound state value.
String renderStateValue(dynamic value) {
  if (value == null) return '';
  if (value is bool) return value ? 'Yes' : 'No';
  if (value is num) {
    final asDouble = value.toDouble();
    if (asDouble == asDouble.roundToDouble()) return asDouble.round().toString();
    return value.toString();
  }
  return value.toString();
}

/// Lists every block of a screen, wired to the runtime engine.
class BlockListView extends StatelessWidget {
  const BlockListView({
    super.key,
    required this.engine,
    required this.screen,
    this.padding = const EdgeInsets.all(16),
  });

  final MiniAppRuntimeEngine engine;
  final ScreenDef screen;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = parseAccent(engine.package.meta.theme.accentHex);
    final blocks = screen.blocks;

    final children = <Widget>[];
    final checklistTotal =
        blocks.where((b) => b.type == BlockType.checklistItem).length;
    if (checklistTotal > 0) {
      var done = 0;
      for (final b in blocks) {
        if (b.type == BlockType.checklistItem &&
            boolOr(engine.stateValue(b.bindKey))) {
          done++;
        }
      }
      children.add(_ProgressChip(done: done, total: checklistTotal, accent: accent));
    }
    for (final block in blocks) {
      children.add(_buildBlock(context, block, accent, theme));
    }
    children.add(const SizedBox(height: 8));

    return ListView(
      padding: padding,
      children: [
        for (final child in children)
          Padding(padding: const EdgeInsets.only(bottom: 12), child: child),
      ],
    );
  }

  Widget _buildBlock(
      BuildContext context, BlockDef block, Color accent, ThemeData theme) {
    switch (block.type) {
      case BlockType.header:
        return Text(
          block.value ?? '',
          style: theme.textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800, height: 1.2),
        );
      case BlockType.text:
        return Text(
          block.value ?? '',
          style: theme.textTheme.bodyMedium?.copyWith(
            height: 1.45,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        );
      case BlockType.bindText:
        final rendered = renderStateValue(engine.stateValue(block.bindKey));
        return Text(
          '${block.prefix ?? ''}$rendered',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        );
      case BlockType.button:
        final action = block.action;
        final enabled = action != null && action.type != ActionType.unknown;
        return SizedBox(
          width: double.infinity,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: enabled ? () => unawaited(engine.dispatch(action!)) : null,
            child: Text(
              block.label ?? block.value ?? 'Button',
              style: const TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 14.5),
            ),
          ),
        );
      case BlockType.checklistItem:
        return _ChecklistRow(engine: engine, block: block, accent: accent);
      case BlockType.cardList:
        return _CardList(engine: engine, block: block, accent: accent);
      case BlockType.unknown:
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border:
                Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Text(
            'Unsupported block type',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        );
    }
  }
}

class _ProgressChip extends StatelessWidget {
  const _ProgressChip({
    required this.done,
    required this.total,
    required this.accent,
  });

  final int done;
  final int total;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline,
              size: 18, color: theme.colorScheme.onSecondaryContainer),
          const SizedBox(width: 8),
          Text(
            '$done / $total done',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: theme.colorScheme.onSecondaryContainer,
            ),
          ),
          const Spacer(),
          SizedBox(
            width: 72,
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : done / total,
              minHeight: 6,
              color: accent,
              backgroundColor: theme.colorScheme.surface,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChecklistRow extends StatelessWidget {
  const _ChecklistRow({
    required this.engine,
    required this.block,
    required this.accent,
  });

  final MiniAppRuntimeEngine engine;
  final BlockDef block;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final key = block.bindKey ?? '';
    final done = boolOr(engine.stateValue(key));
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => engine.toggleBool(key),
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: done ? accent : theme.colorScheme.outlineVariant,
            width: done ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              done ? Icons.check_circle : Icons.radio_button_unchecked,
              color: done ? accent : theme.colorScheme.onSurfaceVariant,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                block.value ?? '',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: done ? FontWeight.w600 : FontWeight.w500,
                  color: done
                      ? theme.colorScheme.onSurfaceVariant
                      : theme.colorScheme.onSurface,
                  decoration: done
                      ? TextDecoration.lineThrough
                      : TextDecoration.none,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardList extends StatelessWidget {
  const _CardList({
    required this.engine,
    required this.block,
    required this.accent,
  });

  final MiniAppRuntimeEngine engine;
  final BlockDef block;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = asList(engine.stateValue(block.bindKey));
    if (items.isEmpty) {
      return Text(
        'Nothing here yet.',
        style: theme.textTheme.bodySmall
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      );
    }
    final action = block.action;
    return Column(
      children: [
        for (final raw in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _MenuCard(
              engine: engine,
              item: asStringKeyedMap(raw),
              action: action,
              accent: accent,
            ),
          ),
      ],
    );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({
    required this.engine,
    required this.item,
    required this.action,
    required this.accent,
  });

  final MiniAppRuntimeEngine engine;
  final Map<String, dynamic> item;
  final ActionDef? action;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = item['title']?.toString();
    final subtitle = item['subtitle']?.toString() ?? '';
    final tappable = action != null && action!.type != ActionType.unknown;
    final card = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (title == null || title.isEmpty) ? 'Untitled' : title,
                  style: const TextStyle(
                      fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
                if (subtitle.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle,
                      style: TextStyle(
                          fontSize: 12.5,
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
          ),
          if (tappable)
            Icon(Icons.add_circle_outline, color: accent, size: 22),
        ],
      ),
    );
    if (!tappable) return card;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => unawaited(engine.dispatch(action!)),
      child: card,
    );
  }
}
