import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

/// Compact HyperOS 4 action button wrapping [MiuixTextButton] with primary, secondary,
/// and danger presets so buttons stay visually uniform across all ECHO views.
class EchoActionButton extends StatelessWidget {
  const EchoActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.primary = false,
    this.danger = false,
    this.compact = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool danger;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = MiuixTheme.of(context).colors;
    final colors = danger
        ? MiuixButtonColors(
            color: c.error.withValues(alpha: 0.16),
            disabledColor: c.disabledSecondaryVariant,
            contentColor: c.error,
            disabledContentColor: c.disabledOnSecondaryVariant,
          )
        : primary
            ? MiuixButtonDefaults.buttonColorsPrimary(context)
            : MiuixButtonDefaults.buttonColors(context);

    return MiuixTextButton(
      label,
      onPressed: onPressed,
      enabled: onPressed != null,
      colors: colors,
      cornerRadius: compact ? 10 : 14,
      minWidth: compact ? 44 : 58,
      minHeight: compact ? 32 : 40,
      insideMargin: compact
          ? const EdgeInsets.symmetric(horizontal: 11, vertical: 6)
          : MiuixButtonDefaults.insideMargin,
      textStyle: TextStyle(fontSize: compact ? 12 : 13.5, fontWeight: FontWeight.w600),
    );
  }
}
