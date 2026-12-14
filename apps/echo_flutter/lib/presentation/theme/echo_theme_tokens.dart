import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

/// Declarative semantic theme tokens parsed from `.echotheme.json` (`WP-7D`).
///
/// Strictly validates color/gradient syntax, rejects external `url(...)` or HTTP links,
/// clamps numeric pixel bounds (e.g. `glassBlurPx <= 64`), and maps directly to
/// [MiuixColors] + Flutter [ThemeExtension].
@immutable
class EchoThemeTokens extends ThemeExtension<EchoThemeTokens> {
  const EchoThemeTokens({
    required this.id,
    required this.name,
    required this.appearance,
    required this.surfaceBgPrimary,
    required this.surfaceBgSidebar,
    required this.surfaceBgElevated,
    required this.glassBlurPx,
    required this.textPrimary,
    required this.textSecondary,
    required this.accentPrimary,
    required this.accentPqcBadge,
    required this.accentDanger,
    required this.bubbleOutgoingColor,
    this.bubbleOutgoingGradient,
    required this.bubbleIncomingColor,
    required this.bubbleRadiusPx,
    required this.borderSubtle,
    required this.routeDirect,
    required this.routeMesh,
    required this.routeTree,
    required this.routeRelay,
    required this.routeOffline,
    this.seedColor,
  });

  /// Built-in default dark theme matching `ThemePackageHelp.md` §1.3.
  factory EchoThemeTokens.midnightOuroboros() {
    return const EchoThemeTokens(
      id: 'org.echo.midnight-ouroboros',
      name: 'Midnight Ouroboros',
      appearance: Brightness.dark,
      surfaceBgPrimary: Color(0xFF0E1621),
      surfaceBgSidebar: Color(0xFF17212B),
      surfaceBgElevated: Color(0xFF1F2C3A),
      glassBlurPx: 16,
      textPrimary: Color(0xFFF5F7FA),
      textSecondary: Color(0xFF8B9BB4),
      accentPrimary: Color(0xFF4EA4F6),
      accentPqcBadge: Color(0xFF38D9A9),
      accentDanger: Color(0xFFFF6B6B),
      bubbleOutgoingColor: Color(0xFF2B5278),
      bubbleOutgoingGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF2B5278), Color(0xFF244566)],
      ),
      bubbleIncomingColor: Color(0xFF182533),
      bubbleRadiusPx: 14,
      borderSubtle: Color(0x14FFFFFF),
      routeDirect: Color(0xFF38D9A9),
      routeMesh: Color(0xFF4EA4F6),
      routeTree: Color(0xFF74C0FC),
      routeRelay: Color(0xFFF59F00),
      routeOffline: Color(0xFF868E96),
      seedColor: Color(0xFF4EA4F6),
    );
  }

  /// Built-in light HyperOS-inspired theme.
  factory EchoThemeTokens.daylightCrystal() {
    return const EchoThemeTokens(
      id: 'org.echo.daylight-crystal',
      name: 'Daylight Crystal',
      appearance: Brightness.light,
      surfaceBgPrimary: Color(0xFFF7F8FA),
      surfaceBgSidebar: Color(0xFFFFFFFF),
      surfaceBgElevated: Color(0xFFEEF2F7),
      glassBlurPx: 18,
      textPrimary: Color(0xFF151A22),
      textSecondary: Color(0xFF606E82),
      accentPrimary: Color(0xFF3482FF),
      accentPqcBadge: Color(0xFF12B886),
      accentDanger: Color(0xFFE03131),
      bubbleOutgoingColor: Color(0xFF3482FF),
      bubbleOutgoingGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF3482FF), Color(0xFF277AF7)],
      ),
      bubbleIncomingColor: Color(0xFFFFFFFF),
      bubbleRadiusPx: 16,
      borderSubtle: Color(0x14000000),
      routeDirect: Color(0xFF12B886),
      routeMesh: Color(0xFF3482FF),
      routeTree: Color(0xFF228BE6),
      routeRelay: Color(0xFFF08C00),
      routeOffline: Color(0xFF868E96),
      seedColor: Color(0xFF3482FF),
    );
  }

  /// Builds dynamic theme tokens from persisted appearance + Monet seed color (or custom JSON).
  factory EchoThemeTokens.fromSettings({
    required Brightness brightness,
    required Color seedColor,
    String? customThemeJson,
  }) {
    if (customThemeJson != null && customThemeJson.trim().isNotEmpty) {
      try {
        return EchoThemeTokens.fromThemeJson(customThemeJson);
      } on FormatException {
        // Fall back to generated theme if persisted custom JSON became invalid.
      }
    }
    final isDark = brightness == Brightness.dark;
    final base = isDark ? EchoThemeTokens.midnightOuroboros() : EchoThemeTokens.daylightCrystal();
    final palette = miuixColorsFromSeed(seed: seedColor, dark: isDark);
    final darkerSeed = Color.lerp(seedColor, Colors.black, isDark ? 0.35 : 0.12) ?? seedColor;
    return EchoThemeTokens(
      id: isDark ? 'org.echo.dynamic-dark' : 'org.echo.dynamic-light',
      name: isDark ? '深色动态主题' : '浅色动态主题',
      appearance: brightness,
      surfaceBgPrimary: isDark ? palette.background : base.surfaceBgPrimary,
      surfaceBgSidebar: isDark ? palette.surface : base.surfaceBgSidebar,
      surfaceBgElevated: palette.surfaceContainer,
      glassBlurPx: base.glassBlurPx,
      textPrimary: palette.onBackground,
      textSecondary: palette.onSurfaceSecondary,
      accentPrimary: seedColor,
      accentPqcBadge: base.accentPqcBadge,
      accentDanger: base.accentDanger,
      bubbleOutgoingColor: seedColor,
      bubbleOutgoingGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [seedColor, darkerSeed],
      ),
      bubbleIncomingColor: isDark ? palette.surfaceContainer : base.bubbleIncomingColor,
      bubbleRadiusPx: base.bubbleRadiusPx,
      borderSubtle: base.borderSubtle,
      routeDirect: base.routeDirect,
      routeMesh: seedColor,
      routeTree: base.routeTree,
      routeRelay: base.routeRelay,
      routeOffline: base.routeOffline,
      seedColor: seedColor,
    );
  }

  /// Parses and strictly validates an `.echotheme.json` document.
  ///
  /// Throws [FormatException] on invalid schema version, forbidden `url(...)`/external links,
  /// malformed color/gradient syntax, >4 gradient stops, or out-of-range pixel values.
  factory EchoThemeTokens.fromThemeJson(String rawJson) {
    final dynamic decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Theme JSON root must be an object');
    }
    final schemaVersion = decoded['schemaVersion'];
    if (schemaVersion != 2) {
      throw FormatException('Unsupported schemaVersion: $schemaVersion (expected 2)');
    }
    final id = decoded['id'];
    final name = decoded['name'];
    if (id is! String || id.trim().isEmpty || name is! String || name.trim().isEmpty) {
      throw const FormatException('Theme id and name must be non-empty strings');
    }
    final appearanceStr = (decoded['appearance'] as String? ?? 'dark').toLowerCase();
    final isDark = switch (appearanceStr) {
      'dark' => true,
      'light' => false,
      _ => throw FormatException('Invalid appearance: $appearanceStr'),
    };
    final base = isDark ? EchoThemeTokens.midnightOuroboros() : EchoThemeTokens.daylightCrystal();

    final seedRaw = decoded['seedColor'];
    final seedColor = seedRaw is String ? parseStrictColor(seedRaw) : base.seedColor;

    final rawTokens = decoded['tokens'];
    if (rawTokens is! Map<String, dynamic>) {
      throw const FormatException('Theme tokens field must be a JSON object');
    }

    for (final entry in rawTokens.entries) {
      final valueStr = entry.value.toString().toLowerCase();
      if (valueStr.contains('url(') ||
          valueStr.contains('http://') ||
          valueStr.contains('https://') ||
          valueStr.contains('data:') ||
          valueStr.contains('@import')) {
        throw FormatException('Forbidden external reference in token ${entry.key}');
      }
    }

    Color colorOr(String key, Color fallback) {
      final v = rawTokens[key];
      if (v == null) return fallback;
      if (v is! String) throw FormatException('Token $key must be a color string');
      return parseStrictColor(v);
    }

    double pxOr(String key, double fallback, {required double min, required double max}) {
      final v = rawTokens[key];
      if (v == null) return fallback;
      if (v is! num) throw FormatException('Token $key must be a number');
      final d = v.toDouble();
      if (d.isNaN || d < min || d > max) {
        throw FormatException('Token $key value $d out of allowed bounds [$min, $max]');
      }
      return d;
    }

    Color outgoingColor = base.bubbleOutgoingColor;
    LinearGradient? outgoingGradient = base.bubbleOutgoingGradient;
    final outgoingRaw = rawTokens['bubble.outgoingBg'];
    if (outgoingRaw != null) {
      if (outgoingRaw is! String) {
        throw const FormatException('bubble.outgoingBg must be a color or linear-gradient string');
      }
      if (outgoingRaw.trim().startsWith('linear-gradient(')) {
        outgoingGradient = parseStrictLinearGradient(outgoingRaw);
        outgoingColor = outgoingGradient.colors.first;
      } else {
        outgoingColor = parseStrictColor(outgoingRaw);
        outgoingGradient = null;
      }
    }

    return EchoThemeTokens(
      id: id,
      name: name,
      appearance: isDark ? Brightness.dark : Brightness.light,
      surfaceBgPrimary: colorOr('surface.bgPrimary', base.surfaceBgPrimary),
      surfaceBgSidebar: colorOr('surface.bgSidebar', base.surfaceBgSidebar),
      surfaceBgElevated: colorOr('surface.bgElevated', base.surfaceBgElevated),
      glassBlurPx: pxOr('surface.glassBlurPx', base.glassBlurPx, min: 0, max: 64),
      textPrimary: colorOr('text.primary', base.textPrimary),
      textSecondary: colorOr('text.secondary', base.textSecondary),
      accentPrimary: colorOr('accent.primary', base.accentPrimary),
      accentPqcBadge: colorOr('accent.pqcBadge', base.accentPqcBadge),
      accentDanger: colorOr('accent.danger', base.accentDanger),
      bubbleOutgoingColor: outgoingColor,
      bubbleOutgoingGradient: outgoingGradient,
      bubbleIncomingColor: colorOr('bubble.incomingBg', base.bubbleIncomingColor),
      bubbleRadiusPx: pxOr('bubble.radiusPx', base.bubbleRadiusPx, min: 0, max: 32),
      borderSubtle: colorOr('border.subtle', base.borderSubtle),
      routeDirect: colorOr('route.directColor', base.routeDirect),
      routeMesh: colorOr('route.meshColor', base.routeMesh),
      routeTree: colorOr('route.treeColor', base.routeTree),
      routeRelay: colorOr('route.relayColor', base.routeRelay),
      routeOffline: colorOr('route.offlineColor', base.routeOffline),
      seedColor: seedColor,
    );
  }

  final String id;
  final String name;
  final Brightness appearance;
  final Color surfaceBgPrimary;
  final Color surfaceBgSidebar;
  final Color surfaceBgElevated;
  final double glassBlurPx;
  final Color textPrimary;
  final Color textSecondary;
  final Color accentPrimary;
  final Color accentPqcBadge;
  final Color accentDanger;
  final Color bubbleOutgoingColor;
  final LinearGradient? bubbleOutgoingGradient;
  final Color bubbleIncomingColor;
  final double bubbleRadiusPx;
  final Color borderSubtle;
  final Color routeDirect;
  final Color routeMesh;
  final Color routeTree;
  final Color routeRelay;
  final Color routeOffline;
  final Color? seedColor;

  /// Maps semantic tokens onto [MiuixColors] (optionally anchored on Monet seed color).
  MiuixColors toMiuixColors() {
    final isDark = appearance == Brightness.dark;
    final base = seedColor != null
        ? miuixColorsFromSeed(seed: seedColor!, dark: isDark)
        : (isDark ? darkColorScheme() : lightColorScheme());
    return base.copy(
      primary: accentPrimary,
      error: accentDanger,
      background: surfaceBgPrimary,
      surface: surfaceBgSidebar,
      surfaceContainer: surfaceBgElevated,
      onBackground: textPrimary,
      onSurface: textPrimary,
      onSurfaceSecondary: textSecondary,
      dividerLine: borderSubtle,
      outline: borderSubtle,
    );
  }

  /// Parses `#RRGGBB`, `#RRGGBBAA`, or `rgba(r, g, b, a)`.
  static Color parseStrictColor(String raw) {
    final s = raw.trim();
    final hex6 = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(s);
    if (hex6 != null) {
      return Color(0xFF000000 | int.parse(hex6.group(1)!, radix: 16));
    }
    final hex8 = RegExp(r'^#([0-9a-fA-F]{8})$').firstMatch(s);
    if (hex8 != null) {
      final rrggbb = int.parse(hex8.group(1)!.substring(0, 6), radix: 16);
      final aa = int.parse(hex8.group(1)!.substring(6, 8), radix: 16);
      return Color((aa << 24) | rrggbb);
    }
    final rgba = RegExp(
      r'^rgba\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(0(?:\.\d+)?|1(?:\.0+)?)\s*\)$',
    ).firstMatch(s);
    if (rgba != null) {
      final r = int.parse(rgba.group(1)!);
      final g = int.parse(rgba.group(2)!);
      final b = int.parse(rgba.group(3)!);
      final a = double.parse(rgba.group(4)!);
      if (r <= 255 && g <= 255 && b <= 255 && a >= 0 && a <= 1) {
        return Color.fromRGBO(r, g, b, a);
      }
    }
    throw FormatException('Invalid color syntax: $raw');
  }

  /// Parses `linear-gradient(<angle>deg, <color> <pct>%, ...)` with 2..=4 stops.
  static LinearGradient parseStrictLinearGradient(String raw) {
    final s = raw.trim();
    if (!s.startsWith('linear-gradient(') || !s.endsWith(')')) {
      throw FormatException('Invalid linear-gradient syntax: $raw');
    }
    final inner = s.substring('linear-gradient('.length, s.length - 1).trim();
    final parts = _splitTopLevelComma(inner);
    if (parts.length < 3 || parts.length > 5) {
      throw FormatException('linear-gradient requires angle + 2..=4 color stops: $raw');
    }
    final angleMatch = RegExp(r'^(-?\d+(?:\.\d+)?)deg$').firstMatch(parts.first.trim());
    if (angleMatch == null) {
      throw FormatException('Invalid gradient angle: ${parts.first}');
    }
    final deg = double.parse(angleMatch.group(1)!);
    final rad = (deg - 90.0) * math.pi / 180.0;
    final dx = math.cos(rad);
    final dy = math.sin(rad);

    final colors = <Color>[];
    final stops = <double>[];
    for (var i = 1; i < parts.length; i++) {
      final seg = parts[i].trim();
      final stopMatch = RegExp(r'^(.+?)\s+(\d{1,3})%$').firstMatch(seg);
      if (stopMatch == null) {
        throw FormatException('Invalid gradient stop: $seg');
      }
      final color = parseStrictColor(stopMatch.group(1)!);
      final pct = int.parse(stopMatch.group(2)!);
      if (pct < 0 || pct > 100) {
        throw FormatException('Gradient stop percentage out of range: $pct%');
      }
      colors.add(color);
      stops.add(pct / 100.0);
    }

    return LinearGradient(
      begin: Alignment(-dx, -dy),
      end: Alignment(dx, dy),
      colors: colors,
      stops: stops,
    );
  }

  static List<String> _splitTopLevelComma(String s) {
    final result = <String>[];
    var depth = 0;
    var start = 0;
    for (var i = 0; i < s.length; i++) {
      final ch = s[i];
      if (ch == '(') depth++;
      if (ch == ')') depth = math.max(0, depth - 1);
      if (ch == ',' && depth == 0) {
        result.add(s.substring(start, i));
        start = i + 1;
      }
    }
    result.add(s.substring(start));
    return result;
  }

  @override
  EchoThemeTokens copyWith({
    Color? surfaceBgPrimary,
    Color? accentPrimary,
  }) {
    return EchoThemeTokens(
      id: id,
      name: name,
      appearance: appearance,
      surfaceBgPrimary: surfaceBgPrimary ?? this.surfaceBgPrimary,
      surfaceBgSidebar: surfaceBgSidebar,
      surfaceBgElevated: surfaceBgElevated,
      glassBlurPx: glassBlurPx,
      textPrimary: textPrimary,
      textSecondary: textSecondary,
      accentPrimary: accentPrimary ?? this.accentPrimary,
      accentPqcBadge: accentPqcBadge,
      accentDanger: accentDanger,
      bubbleOutgoingColor: bubbleOutgoingColor,
      bubbleOutgoingGradient: bubbleOutgoingGradient,
      bubbleIncomingColor: bubbleIncomingColor,
      bubbleRadiusPx: bubbleRadiusPx,
      borderSubtle: borderSubtle,
      routeDirect: routeDirect,
      routeMesh: routeMesh,
      routeTree: routeTree,
      routeRelay: routeRelay,
      routeOffline: routeOffline,
      seedColor: seedColor,
    );
  }

  @override
  EchoThemeTokens lerp(ThemeExtension<EchoThemeTokens>? other, double t) {
    if (other is! EchoThemeTokens) return this;
    return EchoThemeTokens(
      id: t < 0.5 ? id : other.id,
      name: t < 0.5 ? name : other.name,
      appearance: t < 0.5 ? appearance : other.appearance,
      surfaceBgPrimary: Color.lerp(surfaceBgPrimary, other.surfaceBgPrimary, t)!,
      surfaceBgSidebar: Color.lerp(surfaceBgSidebar, other.surfaceBgSidebar, t)!,
      surfaceBgElevated: Color.lerp(surfaceBgElevated, other.surfaceBgElevated, t)!,
      glassBlurPx: glassBlurPx + (other.glassBlurPx - glassBlurPx) * t,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      accentPrimary: Color.lerp(accentPrimary, other.accentPrimary, t)!,
      accentPqcBadge: Color.lerp(accentPqcBadge, other.accentPqcBadge, t)!,
      accentDanger: Color.lerp(accentDanger, other.accentDanger, t)!,
      bubbleOutgoingColor: Color.lerp(bubbleOutgoingColor, other.bubbleOutgoingColor, t)!,
      bubbleOutgoingGradient: t < 0.5 ? bubbleOutgoingGradient : other.bubbleOutgoingGradient,
      bubbleIncomingColor: Color.lerp(bubbleIncomingColor, other.bubbleIncomingColor, t)!,
      bubbleRadiusPx: bubbleRadiusPx + (other.bubbleRadiusPx - bubbleRadiusPx) * t,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      routeDirect: Color.lerp(routeDirect, other.routeDirect, t)!,
      routeMesh: Color.lerp(routeMesh, other.routeMesh, t)!,
      routeTree: Color.lerp(routeTree, other.routeTree, t)!,
      routeRelay: Color.lerp(routeRelay, other.routeRelay, t)!,
      routeOffline: Color.lerp(routeOffline, other.routeOffline, t)!,
      seedColor: Color.lerp(seedColor, other.seedColor, t),
    );
  }
}
