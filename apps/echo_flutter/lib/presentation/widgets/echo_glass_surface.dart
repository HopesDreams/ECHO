import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../../infrastructure/preferences/ui_prefs_store.dart';
import '../theme/echo_theme_tokens.dart';

/// Adaptive HyperOS 4 Liquid Glass surface widget driven by persisted [UiPreferences].
///
/// - When `backdrop` is supplied and `prefs.liquidGlassEnabled` is true, renders a real
///   `flutter_miuix` OS4 [MiuixGlassPanel] using the configured preset (`thin` / `standard` /
///   `frosted` / `vivid`), rim stroke, alpha, and corner radius.
/// - When used inline without an external capture sibling, renders a GPU `BackdropFilter`
///   blur glass surface with specular highlight rim controlled by `glassBlurRadius`,
///   `glassAlpha`, `glassShowStroke`, and `componentCornerRadius`.
/// - When `liquidGlassEnabled` is false, renders a crisp solid Miuix container.
class EchoGlassSurface extends StatelessWidget {
  const EchoGlassSurface({
    super.key,
    required this.prefs,
    required this.tokens,
    required this.child,
    this.backdrop,
    this.padding,
    this.margin,
    this.cornerRadius,
    this.fallbackColor,
  });

  final UiPreferences prefs;
  final EchoThemeTokens tokens;
  final Widget child;
  final MiuixLayerBackdrop? backdrop;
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

    if (backdrop != null) {
      final (style, material) = _resolveMiuixGlassPreset(isDark);
      final stroke = prefs.glassShowStroke
          ? (isDark ? MiuixGlassStrokes.middleDark : MiuixGlassStrokes.middleLight)
          : null;
      return Padding(
        padding: margin ?? EdgeInsets.zero,
        child: MiuixGlassPanel(
          backdrop: backdrop,
          style: style,
          material: material,
          shape: MiuixGlassShape(cornerRadius: radius),
          alpha: prefs.glassAlpha,
          stroke: stroke,
          child: padding != null ? Padding(padding: padding!, child: child) : child,
        ),
      );
    }

    final sigma = (prefs.glassBlurRadius * 0.45).clamp(0.0, 24.0);
    final tintOpacity = switch (prefs.glassPreset) {
      LiquidGlassPreset.thin => (prefs.glassAlpha * 0.52).clamp(0.18, 0.85),
      LiquidGlassPreset.standard => (prefs.glassAlpha * 0.68).clamp(0.25, 0.90),
      LiquidGlassPreset.frosted => (prefs.glassAlpha * 0.82).clamp(0.38, 0.94),
      LiquidGlassPreset.vivid => (prefs.glassAlpha * 0.60).clamp(0.22, 0.88),
    };
    final rimColor = prefs.glassShowStroke
        ? (isDark
            ? Colors.white.withValues(alpha: prefs.glassPreset == LiquidGlassPreset.vivid ? 0.28 : 0.16)
            : Colors.white.withValues(alpha: 0.65))
        : Colors.transparent;

    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: baseColor.withValues(alpha: tintOpacity),
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: rimColor, width: 1.0),
              gradient: prefs.glassPreset == LiquidGlassPreset.vivid
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        tokens.accentPrimary.withValues(alpha: isDark ? 0.16 : 0.10),
                        baseColor.withValues(alpha: tintOpacity),
                      ],
                    )
                  : null,
            ),
            child: padding != null ? Padding(padding: padding!, child: child) : child,
          ),
        ),
      ),
    );
  }

  (MiuixGlassStyle?, MiuixGlassMaterial?) _resolveMiuixGlassPreset(bool isDark) {
    return switch (prefs.glassPreset) {
      LiquidGlassPreset.thin => (
          MiuixGlassStyles.commonSmallThin,
          MiuixGlassMaterials.puredThinGlass(isDark),
        ),
      LiquidGlassPreset.standard => (
          MiuixGlassStyles.commonSmallThin,
          MiuixGlassMaterials.popupViewGlass(isDark),
        ),
      LiquidGlassPreset.frosted => (
          null,
          MiuixGlassMaterials.popupViewGlass(isDark),
        ),
      LiquidGlassPreset.vivid => (
          MiuixGlassStyles.commonSmallThin,
          null,
        ),
    };
  }
}
