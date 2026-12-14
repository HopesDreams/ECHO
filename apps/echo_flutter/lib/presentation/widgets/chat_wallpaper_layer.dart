import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../infrastructure/preferences/ui_prefs_store.dart';
import '../theme/echo_theme_tokens.dart';

/// Pure local procedural chat canvas wallpaper (`zero external assets or URLs`).
///
/// Gives floating HyperOS 4 Liquid Glass headers, composers, and pills genuine depth and
/// soft color refraction while remaining subtle enough for effortless long-form reading.
class ChatWallpaperLayer extends StatelessWidget {
  const ChatWallpaperLayer({
    super.key,
    required this.kind,
    required this.tokens,
  });

  final ChatWallpaperKind kind;
  final EchoThemeTokens tokens;

  @override
  Widget build(BuildContext context) {
    if (kind == ChatWallpaperKind.none) {
      return ColoredBox(color: tokens.surfaceBgPrimary);
    }
    return RepaintBoundary(
      child: CustomPaint(
        painter: _WallpaperPainter(kind: kind, tokens: tokens),
        isComplex: true,
        willChange: false,
      ),
    );
  }
}

class _WallpaperPainter extends CustomPainter {
  const _WallpaperPainter({required this.kind, required this.tokens});

  final ChatWallpaperKind kind;
  final EchoThemeTokens tokens;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = tokens.surfaceBgPrimary);

    final isDark = tokens.appearance == Brightness.dark;
    switch (kind) {
      case ChatWallpaperKind.none:
        return;
      case ChatWallpaperKind.aurora:
        _paintGlow(
          canvas,
          Offset(size.width * 0.18, size.height * 0.16),
          math.max(size.width, size.height) * 0.55,
          tokens.accentPrimary.withValues(alpha: isDark ? 0.14 : 0.12),
        );
        _paintGlow(
          canvas,
          Offset(size.width * 0.84, size.height * 0.78),
          math.max(size.width, size.height) * 0.52,
          tokens.accentPqcBadge.withValues(alpha: isDark ? 0.11 : 0.10),
        );
      case ChatWallpaperKind.mesh:
        _paintGlow(
          canvas,
          Offset(size.width * 0.15, size.height * 0.85),
          math.max(size.width, size.height) * 0.48,
          tokens.accentPrimary.withValues(alpha: isDark ? 0.16 : 0.13),
        );
        _paintGlow(
          canvas,
          Offset(size.width * 0.82, size.height * 0.22),
          math.max(size.width, size.height) * 0.44,
          tokens.accentPqcBadge.withValues(alpha: isDark ? 0.13 : 0.11),
        );
        _paintGlow(
          canvas,
          Offset(size.width * 0.50, size.height * 0.48),
          math.max(size.width, size.height) * 0.36,
          tokens.accentDanger.withValues(alpha: isDark ? 0.06 : 0.05),
        );
      case ChatWallpaperKind.grid:
        _paintGlow(
          canvas,
          Offset(size.width * 0.5, size.height * 0.3),
          math.max(size.width, size.height) * 0.55,
          tokens.accentPrimary.withValues(alpha: isDark ? 0.09 : 0.08),
        );
        final gridPaint = Paint()
          ..color = (isDark ? Colors.white : Colors.black).withValues(alpha: isDark ? 0.035 : 0.04)
          ..strokeWidth = 1.0;
        const step = 32.0;
        for (var x = 0.0; x < size.width; x += step) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
        }
        for (var y = 0.0; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
        }
    }
  }

  void _paintGlow(Canvas canvas, Offset center, double radius, Color color) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [color, color.withValues(alpha: 0.0)],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _WallpaperPainter oldDelegate) {
    return oldDelegate.kind != kind ||
        oldDelegate.tokens.surfaceBgPrimary != tokens.surfaceBgPrimary ||
        oldDelegate.tokens.accentPrimary != tokens.accentPrimary ||
        oldDelegate.tokens.accentPqcBadge != tokens.accentPqcBadge;
  }
}
