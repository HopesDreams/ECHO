import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../../application/echo_api.dart';
import '../../infrastructure/media/echo_chunk_image_provider.dart';

/// Hard safety bounds per `ThemePackageHelp.md` §2.4.
const int kWasmCardMaxDepth = 12;
const int kWasmCardMaxNodes = 256;

/// Allowed declarative widget types for sandboxed WASM mod cards.
const Set<String> kAllowedWasmCardTypes = {
  'column',
  'row',
  'text',
  'button',
  'progress',
  'divider',
  'image',
};

/// Validates a WASM mod declarative UI JSON string against the strict widget whitelist.
///
/// Rejects unknown node types, nesting deeper than [kWasmCardMaxDepth], node counts
/// exceeding [kWasmCardMaxNodes], action URLs, or non-local image references.
Map<String, dynamic> parseAndValidateWasmCardJson(String rawJson) {
  final dynamic decoded = jsonDecode(rawJson);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('WASM card root must be a JSON object');
  }
  var totalNodes = 0;

  void walk(Map<String, dynamic> node, int depth) {
    if (depth > kWasmCardMaxDepth) {
      throw const FormatException('WASM card nesting depth exceeds limit $kWasmCardMaxDepth');
    }
    totalNodes++;
    if (totalNodes > kWasmCardMaxNodes) {
      throw const FormatException('WASM card node count exceeds limit $kWasmCardMaxNodes');
    }
    final type = node['type'];
    if (type is! String || !kAllowedWasmCardTypes.contains(type)) {
      throw FormatException('Disallowed WASM card node type: $type');
    }

    switch (type) {
      case 'column':
      case 'row':
        final children = node['children'];
        if (children is! List<dynamic>) {
          throw FormatException('$type node requires a children list');
        }
        for (final child in children) {
          if (child is! Map<String, dynamic>) {
            throw const FormatException('Child node must be a JSON object');
          }
          walk(child, depth + 1);
        }
      case 'text':
        if (node['value'] is! String) {
          throw const FormatException('text node requires string value');
        }
      case 'button':
        final label = node['label'];
        final actionId = node['action_id'];
        if (label is! String || actionId is! String || actionId.isEmpty) {
          throw const FormatException('button node requires label and action_id');
        }
        final lower = actionId.toLowerCase();
        if (lower.contains('http://') ||
            lower.contains('https://') ||
            lower.contains('javascript:')) {
          throw FormatException('button action_id must not contain URLs: $actionId');
        }
      case 'progress':
        final val = node['value'];
        if (val is! num || val.isNaN || val < 0 || val > 1) {
          throw FormatException('progress value must be within [0, 1], got $val');
        }
      case 'divider':
        break;
      case 'image':
        final chunkRef = node['chunk_ref'];
        if (chunkRef is! String ||
            chunkRef.isEmpty ||
            chunkRef.contains('://') ||
            chunkRef.contains('..')) {
          throw FormatException('image node must reference a local chunk_ref: $chunkRef');
        }
    }
  }

  walk(decoded, 1);
  return decoded;
}

/// Renders a validated WASM mod declarative JSON card strictly using whitelisted native
/// Flutter & `flutter_miuix` widgets (zero HTML/JS execution surface).
class WasmCardRenderer extends StatelessWidget {
  const WasmCardRenderer({
    super.key,
    required this.rawJson,
    required this.api,
    required this.accountId,
    this.onAction,
  });

  final String rawJson;
  final EchoApi api;
  final String accountId;
  final ValueChanged<String>? onAction;

  @override
  Widget build(BuildContext context) {
    try {
      final root = parseAndValidateWasmCardJson(rawJson);
      return MiuixCard(
        cornerRadius: 14,
        insideMargin: const EdgeInsets.all(12),
        child: _buildNode(context, root),
      );
    } on FormatException catch (e) {
      return MiuixCard(
        cornerRadius: 12,
        insideMargin: const EdgeInsets.all(10),
        child: MiuixText(
          '已拦截非法模组卡片：${e.message}',
          style: TextStyle(
            color: MiuixTheme.of(context).colors.error,
            fontSize: 12,
          ),
        ),
      );
    }
  }

  Widget _buildNode(BuildContext context, Map<String, dynamic> node) {
    final type = node['type'] as String;
    switch (type) {
      case 'column':
        final spacing = (node['spacing'] as num?)?.toDouble().clamp(0.0, 24.0) ?? 8.0;
        final children = (node['children'] as List<dynamic>).cast<Map<String, dynamic>>();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) SizedBox(height: spacing),
              _buildNode(context, children[i]),
            ],
          ],
        );
      case 'row':
        final spacing = (node['spacing'] as num?)?.toDouble().clamp(0.0, 24.0) ?? 8.0;
        final children = (node['children'] as List<dynamic>).cast<Map<String, dynamic>>();
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) SizedBox(width: spacing),
              Flexible(child: _buildNode(context, children[i])),
            ],
          ],
        );
      case 'text':
        final value = node['value'] as String;
        final styleName = node['style'] as String? ?? 'body';
        final textStyles = MiuixTheme.of(context).textStyles;
        final style = switch (styleName) {
          'title' => textStyles.title4,
          'caption' => textStyles.footnote1,
          _ => textStyles.body2,
        };
        return MiuixText(value, style: style);
      case 'button':
        final label = node['label'] as String;
        final actionId = node['action_id'] as String;
        return MiuixTextButton(
          label,
          onPressed: onAction == null ? null : () => onAction!(actionId),
        );
      case 'progress':
        final progress = (node['value'] as num).toDouble().clamp(0.0, 1.0);
        return MiuixLinearProgressIndicator(progress: progress);
      case 'divider':
        return const MiuixHorizontalDivider();
      case 'image':
        final chunkRef = node['chunk_ref'] as String;
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image(
            image: EchoChunkImageProvider(
              api: api,
              accountId: accountId,
              chunkRef: chunkRef,
            ),
            height: 160,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stack) => const MiuixText('[加密媒体分片不可用]'),
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}
