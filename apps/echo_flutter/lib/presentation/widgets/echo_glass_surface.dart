import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../infrastructure/preferences/ui_prefs_store.dart';
import '../theme/echo_theme_tokens.dart';

/// Hardware-accelerated Liquid Glass surface widget driven by persisted [UiPreferences].
///
/// Uses Flutter's native single-pass GPU `BackdropFilter` blur + specular sheen + rim stroke
/// (zero synchronous `toImageSync` readbacks and zero repaint-feedback loops on Linux/Windows/Android),
/// while faithfully applying every user-configured slider:
/// - `liquidGlassEnabled` (on/off)
/// - `glassPreset` (`thin` / `standard` / `frosted` / `vivid`)
/// - `glassBlurRadius` (`0..48 dp`)
/// - `glassAlpha` (`0.35..1.0`)
/// - `glassShowStroke` (specular glass edge highlight)
/// - `componentCornerRadius` (`8..28 dp`)
class EchoGlassSurface extends StatelessWidget {
  const EchoGlassSurface({
    super.key,
    required this.prefs,
    required this.tokens,
    required this.child,
    this.padding,
    this.margin,
    this.cornerRadius,
    this.fallbackColor,
  });

  final UiPreferences prefs;
  final EchoThemeTokens tokens;
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? cornerRadius;
  final Color? fallbackColor;

  @override
  Widget build(BuildContext context) {
    final radius = cornerRadius ?? prefs.componentCornerRadius;
    final isDark = tokens.appearance == Brightness.dark;
    final baseColor = fallbackColor ?? tokens.surfaceBgSidebar;

    if (!prefs.liquidGlassEnabled) {
      return Container(
        margin: margin,
        padding: padding,
        decoration: BoxDecoration(
          color: baseColor,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: tokens.borderSubtle),
        ),
        child: child,
      );
    }

    final presetBlurScale = switch (prefs.glassPreset) {
      LiquidGlassPreset.thin => 0.32,
      LiquidGlassPreset.standard => 0.45,
      LiquidGlassPreset.frosted => 0.62,
      LiquidGlassPreset.vivid => 0.50,
    };
    final sigma = (prefs.glassBlurRadius * presetBlurScale).clamp(0.0, 28.0);

    final tintOpacity = switch (prefs.glassPreset) {
      LiquidGlassPreset.thin => (prefs.glassAlpha * 0.48).clamp(0.16, 0.82),
      LiquidGlassPreset.standard => (prefs.glassAlpha * 0.66).clamp(0.24, 0.88),
      LiquidGlassPreset.frosted => (prefs.glassAlpha * 0.82).clamp(0.36, 0.94),
      LiquidGlassPreset.vivid => (prefs.glassAlpha * 0.58).clamp(0.20, 0.86),
    };

    final rimColor = prefs.glassShowStroke
        ? (isDark
            ? Colors.white.withValues(
                alpha: prefs.glassPreset == LiquidGlassPreset.vivid ? 0.30 : 0.16,
              )
            : Colors.white.withValues(
                alpha: prefs.glassPreset == LiquidGlassPreset.vivid ? 0.85 : 0.68,
              ))
        : Colors.transparent;

    final Gradient glassGradient = switch (prefs.glassPreset) {
      LiquidGlassPreset.vivid => LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            tokens.accentPrimary.withValues(alpha: isDark ? 0.22 : 0.16),
            baseColor.withValues(alpha: tintOpacity),
            tokens.accentPqcBadge.withValues(alpha: isDark ? 0.14 : 0.10),
          ],
        ),
      LiquidGlassPreset.thin => LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: isDark ? 0.08 : 0.36),
            baseColor.withValues(alpha: tintOpacity),
          ],
        ),
      LiquidGlassPreset.frosted => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            baseColor.withValues(alpha: (tintOpacity + 0.06).clamp(0.0, 0.96)),
            baseColor.withValues(alpha: tintOpacity),
          ],
        ),
      LiquidGlassPreset.standard => LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: isDark ? 0.06 : 0.28),
            baseColor.withValues(alpha: tintOpacity),
          ],
        ),
    };

    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.08),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(
              sigmaX: sigma,
              sigmaY: sigma,
              tileMode: TileMode.clamp,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                gradient: glassGradient,
                border: Border.all(
                  color: rimColor,
                  width: prefs.glassShowStroke ? 1.0 : 0.0,
                ),
              ),
              child: padding != null ? Padding(padding: padding!, child: child) : child,
            ),
          ),
        ),
      ),
    );
  }
}
