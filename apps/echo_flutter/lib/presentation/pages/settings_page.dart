import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/providers.dart';
import '../../infrastructure/i18n/lang_pack_store.dart';
import '../../infrastructure/preferences/ui_prefs_store.dart';
import '../theme/echo_theme_tokens.dart';
import '../widgets/crypto_quiz_sheet.dart';
import '../widgets/echo_glass_surface.dart';
import 'auth_page.dart';
import 'devices_page.dart';
import 'topology_settings_page.dart';

/// Production Settings Page with persisted controls for:
/// - Hot-loaded `.echolang.json` language packs (instant switch, directory watch, template export,
///   JSON paste & live reload without recompiling)
/// - HyperOS 4 Liquid Glass & component effects (`MiuixGlassPanel` live shader preview,
///   preset, blur radius, alpha, rim stroke, component corner radius)
/// - Font scale (`75%..135%`)
/// - Appearance mode & Monet seed color + `.echotheme.json` import
/// - Global default 4D multi-select crypto policy, `FLAG_SECURE`, adaptive routing, devices, auth
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  static const List<(String, String)> _seedPresets = [
    ('Blue', '#4EA4F6'),
    ('Teal', '#12B886'),
    ('Violet', '#7950F2'),
    ('Amber', '#F08C00'),
    ('Crimson', '#FA5252'),
    ('Cyan', '#15AABF'),
    ('Rose', '#E64980'),
    ('Indigo', '#5C7CFA'),
  ];

  final MiuixLayerBackdrop _previewBackdrop = MiuixLayerBackdrop();
  final _customHexCtrl = TextEditingController();
  final _customThemeJsonCtrl = TextEditingController();
  final _langPackJsonCtrl = TextEditingController();

  String? _langFeedback;
  bool _langFeedbackIsError = false;
  String? _themeFeedback;
  bool _themeFeedbackIsError = false;

  @override
  void dispose() {
    _previewBackdrop.dispose();
    _customHexCtrl.dispose();
    _customThemeJsonCtrl.dispose();
    _langPackJsonCtrl.dispose();
    super.dispose();
  }

  Future<void> _rescanLangPacks() async {
    final s = ref.read(stringsProvider);
    final packs = await ref.read(langCatalogProvider.notifier).reload();
    if (!mounted) return;
    setState(() {
      _langFeedback = s.t('settings.langReloaded', {'count': packs.length});
      _langFeedbackIsError = false;
    });
  }

  Future<void> _exportLangTemplate() async {
    final s = ref.read(stringsProvider);
    final path = await ref
        .read(langCatalogProvider.notifier)
        .exportTemplate(baseCode: s.code == 'zh-CN' ? 'zh-CN' : 'en-US');
    if (!mounted) return;
    setState(() {
      _langFeedback = s.t('settings.langExported', {'path': path});
      _langFeedbackIsError = false;
    });
  }

  Future<void> _importLangPack() async {
    final raw = _langPackJsonCtrl.text.trim();
    if (raw.isEmpty) return;
    final s = ref.read(stringsProvider);
    try {
      final pack = await ref.read(langCatalogProvider.notifier).importPack(raw);
      await ref.read(uiPrefsProvider.notifier).setLocaleCode(pack.code);
      _langPackJsonCtrl.clear();
      if (!mounted) return;
      final updatedStrings = ref.read(stringsProvider);
      setState(() {
        _langFeedback = updatedStrings.t(
          'settings.langImported',
          {'name': pack.name, 'code': pack.code},
        );
        _langFeedbackIsError = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _langFeedback = s.t('settings.langImportError', {'error': e.toString()});
        _langFeedbackIsError = true;
      });
    }
  }

  Future<void> _applyCustomHex() async {
    final s = ref.read(stringsProvider);
    final raw = _customHexCtrl.text.trim();
    final normalized = raw.startsWith('#') ? raw : '#$raw';
    if (!RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(normalized)) {
      setState(() {
        _themeFeedback = s.t('settings.hexInvalid');
        _themeFeedbackIsError = true;
      });
      return;
    }
    await ref.read(uiPrefsProvider.notifier).setSeedColorHex(normalized);
    setState(() {
      _themeFeedback = s.t('settings.hexApplied', {'hex': normalized});
      _themeFeedbackIsError = false;
    });
  }

  Future<void> _applyCustomThemeJson() async {
    final s = ref.read(stringsProvider);
    final raw = _customThemeJsonCtrl.text.trim();
    if (raw.isEmpty) return;
    try {
      await ref.read(echoApiProvider).validateThemeJson(raw);
      await ref.read(uiPrefsProvider.notifier).applyCustomThemeJson(raw);
      setState(() {
        _themeFeedback = s.t('settings.themeApplied');
        _themeFeedbackIsError = false;
      });
    } on Object catch (e) {
      setState(() {
        _themeFeedback = s.t('settings.themeError', {'error': e.toString()});
        _themeFeedbackIsError = true;
      });
    }
  }

  void _openDefaultCryptoQuiz(BuildContext context, EchoThemeTokens tokens) {
    final current = ref.read(globalDefaultCryptoPolicyProvider);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: tokens.surfaceBgSidebar,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.88,
        child: CryptoQuizSheet(
          initialPolicy: current,
          tokens: tokens,
          onApply: (policy, _) async {
            ref.read(globalDefaultCryptoPolicyProvider.notifier).state = policy;
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(uiPrefsProvider);
    final tokens = ref.watch(activeThemeTokensProvider);
    final s = ref.watch(stringsProvider);
    final packs = ref.watch(langCatalogProvider);
    final langStore = ref.read(langPackStoreProvider);
    final notifier = ref.read(uiPrefsProvider.notifier);
    final activeAccountId = ref.watch(activeAccountIdProvider);

    return MiuixScaffold(
      containerColor: tokens.surfaceBgPrimary,
      topBar: MiuixSmallTopAppBar(
        title: s.t('common.settings'),
        navigationIcon: MiuixIconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Icon(Icons.arrow_back),
        ),
      ),
      content: (padding) => ListView(
        padding: padding + const EdgeInsets.all(16),
        children: [
          MiuixSmallTitle(s.t('settings.sectionLang')),
          _buildLanguageCard(prefs, tokens, s, packs, langStore, notifier),
          const SizedBox(height: 18),
          MiuixSmallTitle(s.t('settings.sectionGlass')),
          _buildLiquidGlassPreviewCard(prefs, tokens, s),
          const SizedBox(height: 12),
          MiuixCard(
            cornerRadius: prefs.componentCornerRadius,
            insideMargin: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MiuixSwitchPreference(
                  title: s.t('settings.glassEnableTitle'),
                  summary: s.t('settings.glassEnableSummary'),
                  value: prefs.liquidGlassEnabled,
                  onChanged: (v) => notifier.setLiquidGlassEnabled(v),
                ),
                const SizedBox(height: 10),
                MiuixText(
                  s.t('settings.glassPresetLabel'),
                  style: TextStyle(fontSize: 12, color: tokens.textSecondary),
                ),
                const SizedBox(height: 6),
                MiuixTabRow(
                  tabs: [
                    s.t('settings.glassPresetThin'),
                    s.t('settings.glassPresetStandard'),
                    s.t('settings.glassPresetFrosted'),
                    s.t('settings.glassPresetVivid'),
                  ],
                  selectedTabIndex: switch (prefs.glassPreset) {
                    LiquidGlassPreset.thin => 0,
                    LiquidGlassPreset.standard => 1,
                    LiquidGlassPreset.frosted => 2,
                    LiquidGlassPreset.vivid => 3,
                  },
                  onTabSelected: (i) {
                    final preset = switch (i) {
                      0 => LiquidGlassPreset.thin,
                      2 => LiquidGlassPreset.frosted,
                      3 => LiquidGlassPreset.vivid,
                      _ => LiquidGlassPreset.standard,
                    };
                    notifier.setGlassPreset(preset);
                  },
                ),
                const SizedBox(height: 14),
                MiuixText(
                  s.t('settings.glassBlurLabel', {'dp': prefs.glassBlurRadius.round()}),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                MiuixSlider(
                  value: prefs.glassBlurRadius,
                  min: 0,
                  max: 48,
                  steps: 16,
                  enabled: prefs.liquidGlassEnabled,
                  onValueChanged: (v) => notifier.setGlassBlurRadius(v),
                ),
                const SizedBox(height: 12),
                MiuixText(
                  s.t('settings.glassAlphaLabel', {'percent': (prefs.glassAlpha * 100).round()}),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                MiuixSlider(
                  value: prefs.glassAlpha,
                  min: 0.35,
                  max: 1.0,
                  steps: 13,
                  enabled: prefs.liquidGlassEnabled,
                  onValueChanged: (v) => notifier.setGlassAlpha(v),
                ),
                const SizedBox(height: 10),
                MiuixSwitchPreference(
                  title: s.t('settings.glassStrokeTitle'),
                  summary: s.t('settings.glassStrokeSummary'),
                  value: prefs.glassShowStroke,
                  enabled: prefs.liquidGlassEnabled,
                  onChanged: (v) => notifier.setGlassShowStroke(v),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: MiuixText(
                        s.t(
                          'settings.cornerRadiusLabel',
                          {'dp': prefs.componentCornerRadius.round()},
                        ),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                    MiuixTextButton(
                      s.t('settings.resetEffects'),
                      onPressed: () => notifier.resetVisualEffects(),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                MiuixSlider(
                  value: prefs.componentCornerRadius,
                  min: 8,
                  max: 28,
                  steps: 10,
                  showKeyPoints: true,
                  onValueChanged: (v) => notifier.setComponentCornerRadius(v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          MiuixSmallTitle(s.t('settings.sectionFont')),
          MiuixCard(
            cornerRadius: prefs.componentCornerRadius,
            insideMargin: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: MiuixText(
                        s.t('settings.fontScaleLabel', {'percent': (prefs.fontScale * 100).round()}),
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                    ),
                    MiuixTextButton(
                      s.t('common.resetDefault'),
                      onPressed: () => notifier.setFontScale(0.88),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                MiuixSlider(
                  value: prefs.fontScale,
                  min: 0.75,
                  max: 1.35,
                  steps: 12,
                  showKeyPoints: true,
                  onValueChanged: (v) => notifier.setFontScale(v),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tokens.surfaceBgPrimary,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: tokens.borderSubtle),
                  ),
                  child: MiuixText(
                    s.t('settings.fontPreview', {'percent': (prefs.fontScale * 100).round()}),
                    style: TextStyle(color: tokens.textPrimary, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          MiuixSmallTitle(s.t('settings.sectionTheme')),
          MiuixCard(
            cornerRadius: prefs.componentCornerRadius,
            insideMargin: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MiuixTabRow(
                  tabs: [
                    s.t('settings.modeDark'),
                    s.t('settings.modeLight'),
                    s.t('settings.modeSystem'),
                  ],
                  selectedTabIndex: switch (prefs.appearanceMode) {
                    AppAppearanceMode.dark => 0,
                    AppAppearanceMode.light => 1,
                    AppAppearanceMode.system => 2,
                  },
                  onTabSelected: (idx) {
                    final mode = switch (idx) {
                      1 => AppAppearanceMode.light,
                      2 => AppAppearanceMode.system,
                      _ => AppAppearanceMode.dark,
                    };
                    notifier.setAppearanceMode(mode);
                  },
                ),
                const SizedBox(height: 14),
                MiuixText(
                  s.t('settings.seedColorLabel', {'hex': prefs.seedColorHex}),
                  style: TextStyle(fontSize: 13, color: tokens.textSecondary),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final item in _seedPresets)
                      _buildColorSwatch(
                        label: item.$1,
                        hex: item.$2,
                        selected: prefs.customThemeJson == null &&
                            prefs.seedColorHex.toUpperCase() == item.$2.toUpperCase(),
                        tokens: tokens,
                        onTap: () => notifier.setSeedColorHex(item.$2),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: MiuixTextField(
                        controller: _customHexCtrl,
                        label: s.t('settings.customHexHint'),
                        useLabelAsPlaceholder: true,
                        singleLine: true,
                        onSubmitted: (_) => _applyCustomHex(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    MiuixTextButton(s.t('settings.applyHex'), onPressed: _applyCustomHex),
                  ],
                ),
                const SizedBox(height: 14),
                const MiuixHorizontalDivider(),
                const SizedBox(height: 12),
                MiuixText(
                  s.t('settings.importThemeTitle'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                MiuixTextField(
                  controller: _customThemeJsonCtrl,
                  label: s.t('settings.importThemeHint'),
                  minLines: 2,
                  maxLines: 4,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    MiuixTextButton(s.t('settings.applyThemeBtn'), onPressed: _applyCustomThemeJson),
                    const SizedBox(width: 8),
                    if (prefs.customThemeJson != null)
                      MiuixTextButton(
                        s.t('settings.clearThemeBtn'),
                        onPressed: () async {
                          await notifier.resetCustomTheme();
                          setState(() {
                            _themeFeedback = s.t('settings.themeReset');
                            _themeFeedbackIsError = false;
                          });
                        },
                      ),
                  ],
                ),
                if (_themeFeedback != null) ...[
                  const SizedBox(height: 8),
                  MiuixText(
                    _themeFeedback!,
                    style: TextStyle(
                      fontSize: 12,
                      color: _themeFeedbackIsError ? tokens.accentDanger : tokens.accentPqcBadge,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          MiuixSmallTitle(s.t('settings.sectionSecurity')),
          MiuixCard(
            cornerRadius: prefs.componentCornerRadius,
            child: Column(
              children: [
                MiuixArrowPreference(
                  title: s.t('settings.defaultCryptoTitle'),
                  summary: ref.watch(globalDefaultCryptoPolicyProvider).estimateCost().badgeSummary,
                  onClick: () => _openDefaultCryptoQuiz(context, tokens),
                ),
                MiuixSwitchPreference(
                  title: s.t('settings.flagSecureTitle'),
                  summary: s.t('settings.flagSecureSummary'),
                  value: prefs.flagSecureEnabled,
                  onChanged: (v) => notifier.setFlagSecure(v),
                ),
                MiuixArrowPreference(
                  title: s.t('settings.topologyTitle'),
                  summary: s.t('settings.topologySummary'),
                  onClick: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const TopologySettingsPage()),
                  ),
                ),
                if (activeAccountId != null)
                  MiuixArrowPreference(
                    title: s.t('settings.devicesTitle'),
                    summary: s.t('settings.devicesSummary'),
                    onClick: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => DevicesPage(accountId: activeAccountId),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          MiuixSmallTitle(s.t('settings.sectionAccount')),
          MiuixCard(
            cornerRadius: prefs.componentCornerRadius,
            child: Column(
              children: [
                MiuixArrowPreference(
                  title: s.t('settings.addAccountTitle'),
                  summary: s.t('settings.addAccountSummary'),
                  onClick: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AuthPage(allowCancel: true),
                    ),
                  ),
                ),
                if (activeAccountId != null)
                  MiuixArrowPreference(
                    title: s.t('settings.logoutTitle', {'accountId': activeAccountId}),
                    summary: s.t('settings.logoutSummary'),
                    onClick: () async {
                      await ref.read(echoApiProvider).logoutAccount(activeAccountId);
                      ref.read(activeAccountIdProvider.notifier).state = null;
                      ref.read(selectedConversationIdProvider.notifier).state = null;
                      ref.invalidate(accountsProvider);
                      if (context.mounted) {
                        Navigator.of(context).popUntil((route) => route.isFirst);
                      }
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageCard(
    UiPreferences prefs,
    EchoThemeTokens tokens,
    EchoStrings s,
    List<LangPack> packs,
    LangPackStore langStore,
    UiPrefsNotifier notifier,
  ) {
    final selectedCode = prefs.localeCode;
    return MiuixCard(
      cornerRadius: prefs.componentCornerRadius,
      insideMargin: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildLangChip(
                label: s.t('settings.langSystem'),
                selected: selectedCode == null || selectedCode.isEmpty,
                tokens: tokens,
                onTap: () => notifier.setLocaleCode(null),
              ),
              for (final pack in packs)
                _buildLangChip(
                  label: pack.isBuiltIn
                      ? '${pack.name} (${pack.code})'
                      : '${pack.name} (${pack.code} · ${s.t('settings.langExternalTag')})',
                  selected: selectedCode?.toLowerCase() == pack.code.toLowerCase(),
                  tokens: tokens,
                  onTap: () => notifier.setLocaleCode(pack.code),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SelectableText(
            s.t('settings.langDirHint', {'path': langStore.directoryPath}),
            style: TextStyle(fontSize: 12, color: tokens.textSecondary),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              MiuixTextButton(s.t('settings.langRescan'), onPressed: _rescanLangPacks),
              MiuixTextButton(s.t('settings.langExportTemplate'), onPressed: _exportLangTemplate),
            ],
          ),
          const SizedBox(height: 12),
          MiuixTextField(
            controller: _langPackJsonCtrl,
            label: s.t('settings.langPasteHint'),
            minLines: 2,
            maxLines: 4,
          ),
          const SizedBox(height: 8),
          MiuixTextButton(s.t('settings.langImportBtn'), onPressed: _importLangPack),
          if (_langFeedback != null) ...[
            const SizedBox(height: 8),
            MiuixText(
              _langFeedback!,
              style: TextStyle(
                fontSize: 12,
                color: _langFeedbackIsError ? tokens.accentDanger : tokens.accentPqcBadge,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLangChip({
    required String label,
    required bool selected,
    required EchoThemeTokens tokens,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? tokens.accentPrimary.withValues(alpha: 0.22) : tokens.surfaceBgPrimary,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? tokens.accentPrimary : tokens.borderSubtle,
            width: selected ? 1.6 : 1.0,
          ),
        ),
        child: MiuixText(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? tokens.accentPrimary : tokens.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildLiquidGlassPreviewCard(
    UiPreferences prefs,
    EchoThemeTokens tokens,
    EchoStrings s,
  ) {
    final presetName = switch (prefs.glassPreset) {
      LiquidGlassPreset.thin => s.t('settings.glassPresetThin'),
      LiquidGlassPreset.standard => s.t('settings.glassPresetStandard'),
      LiquidGlassPreset.frosted => s.t('settings.glassPresetFrosted'),
      LiquidGlassPreset.vivid => s.t('settings.glassPresetVivid'),
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(prefs.componentCornerRadius),
      child: SizedBox(
        height: 156,
        child: Stack(
          children: [
            Positioned.fill(
              child: MiuixLayerBackdropCapture(
                backdrop: _previewBackdrop,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        tokens.accentPrimary,
                        tokens.accentPqcBadge,
                        tokens.surfaceBgElevated,
                      ],
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        left: 24,
                        top: 18,
                        child: Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.28),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 36,
                        bottom: 12,
                        child: Container(
                          width: 112,
                          height: 112,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: tokens.accentDanger.withValues(alpha: 0.35),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Center(
              child: SizedBox(
                width: 340,
                child: EchoGlassSurface(
                  prefs: prefs,
                  tokens: tokens,
                  backdrop: _previewBackdrop,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MiuixText(
                        prefs.liquidGlassEnabled
                            ? s.t('settings.glassPreviewOn', {'preset': presetName})
                            : s.t('settings.glassPreviewOff'),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      MiuixText(
                        s.t('settings.glassPreviewMeta', {
                          'blur': prefs.glassBlurRadius.round(),
                          'alpha': (prefs.glassAlpha * 100).round(),
                          'radius': prefs.componentCornerRadius.round(),
                        }),
                        style: TextStyle(fontSize: 12, color: tokens.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColorSwatch({
    required String label,
    required String hex,
    required bool selected,
    required EchoThemeTokens tokens,
    required VoidCallback onTap,
  }) {
    final color = EchoThemeTokens.parseStrictColor(hex);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.22) : tokens.surfaceBgPrimary,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : tokens.borderSubtle,
            width: selected ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            MiuixText(
              label,
              style: TextStyle(fontSize: 12, color: tokens.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}
