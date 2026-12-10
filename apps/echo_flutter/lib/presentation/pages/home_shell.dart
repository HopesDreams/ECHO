import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/models.dart';
import '../../application/providers.dart';
import '../../infrastructure/i18n/lang_pack_store.dart';
import '../../infrastructure/preferences/ui_prefs_store.dart';
import '../theme/echo_theme_tokens.dart';
import '../widgets/crypto_quiz_sheet.dart';
import '../widgets/echo_glass_surface.dart';
import '../widgets/route_badge.dart';
import '../widgets/wasm_card_renderer.dart';
import 'auth_page.dart';
import 'devices_page.dart';
import 'settings_page.dart';
import 'topology_settings_page.dart';

/// Production Responsive ECHO v2.1 Home Shell backed directly by `libecho_bridge` (SQLCipher +
/// Four-Dimensional Multi-Select Crypto + Adaptive Overlay Routing + HyperOS 4 Liquid Glass).
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  static const List<String> _folderIds = ['all', 'dm', 'group'];

  final TextEditingController _composerController = TextEditingController();
  Timer? _syncTimer;
  bool _syncing = false;
  bool _sending = false;
  String? _sendError;
  bool _showDetailsPanel = true;
  bool _mobileInChat = false;

  @override
  void initState() {
    super.initState();
    _syncTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      unawaited(_syncIncomingMessages());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_syncIncomingMessages());
    });
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _composerController.dispose();
    super.dispose();
  }

  Future<void> _syncIncomingMessages() async {
    if (_syncing || !mounted) return;
    final accountId = ref.read(activeAccountIdProvider);
    if (accountId == null || accountId.isEmpty) return;
    _syncing = true;
    try {
      final count = await ref.read(echoApiProvider).syncMessages(accountId);
      if (count > 0 && mounted) {
        ref.invalidate(conversationsProvider);
        final convId = ref.read(selectedConversationIdProvider);
        if (convId != null && convId.isNotEmpty) {
          ref.invalidate(messagesProvider((accountId: accountId, conversationId: convId)));
        }
      }
    } on Object {
      // Transient polling errors do not disrupt active typing; explicit sends surface errors.
    } finally {
      _syncing = false;
    }
  }

  Future<void> _sendMessage(String accountId, String convId) async {
    final text = _composerController.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
      await ref.read(echoApiProvider).sendText(accountId, convId, text);
      _composerController.clear();
      ref.invalidate(messagesProvider((accountId: accountId, conversationId: convId)));
      ref.invalidate(conversationsProvider);
    } on Object catch (e) {
      if (mounted) {
        final msg = e
            .toString()
            .replaceFirst('Bad state: ', '')
            .replaceFirst('Invalid argument(s): ', '');
        setState(() => _sendError = msg);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _openCreateConversationDialog(
    BuildContext context,
    String accountId,
    EchoThemeTokens tokens,
    EchoStrings s,
  ) async {
    final peerCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    var isGroup = false;
    String? dialogError;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: tokens.surfaceBgSidebar,
          title: MiuixText(
            s.t('home.newConvTitle'),
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: tokens.textPrimary),
          ),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MiuixTextField(
                  controller: peerCtrl,
                  label: isGroup ? s.t('home.newConvPeerGroup') : s.t('home.newConvPeerDm'),
                  singleLine: true,
                ),
                const SizedBox(height: 10),
                MiuixTextField(
                  controller: titleCtrl,
                  label: s.t('home.newConvRemark'),
                  singleLine: true,
                ),
                const SizedBox(height: 10),
                MiuixSwitchPreference(
                  title: s.t('home.newConvIsGroup'),
                  value: isGroup,
                  onChanged: (v) => setDialogState(() => isGroup = v),
                ),
                if (dialogError != null) ...[
                  const SizedBox(height: 8),
                  MiuixText(
                    dialogError!,
                    style: TextStyle(color: tokens.accentDanger, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            MiuixTextButton(s.t('common.cancel'), onPressed: () => Navigator.of(ctx).pop()),
            MiuixTextButton(
              s.t('home.newConvCreate'),
              colors: MiuixButtonDefaults.buttonColorsPrimary(ctx),
              onPressed: () async {
                if (peerCtrl.text.trim().isEmpty) return;
                try {
                  final created = await ref.read(echoApiProvider).createConversation(
                        accountId: accountId,
                        peerId: peerCtrl.text.trim(),
                        title: titleCtrl.text.trim(),
                        isGroup: isGroup,
                      );
                  ref.invalidate(conversationsProvider);
                  ref.read(selectedConversationIdProvider.notifier).state = created.id;
                  if (ctx.mounted) Navigator.of(ctx).pop();
                } on Object catch (e) {
                  setDialogState(() {
                    dialogError = e
                        .toString()
                        .replaceFirst('Bad state: ', '')
                        .replaceFirst('Invalid argument(s): ', '');
                  });
                }
              },
            ),
          ],
        ),
      ),
    );
    peerCtrl.dispose();
    titleCtrl.dispose();
  }

  void _openCryptoQuiz(
    BuildContext context,
    String accountId,
    ConversationSummary conv,
    EchoThemeTokens tokens,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: tokens.surfaceBgSidebar,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.88,
        child: CryptoQuizSheet(
          initialPolicy: conv.cryptoPolicy,
          tokens: tokens,
          onApply: (policy, dualSignedApproved) async {
            await ref.read(echoApiProvider).updateConversationPolicy(
                  accountId,
                  conv.id,
                  policy,
                  dualSignedApproved: dualSignedApproved,
                );
            ref.invalidate(conversationsProvider);
            ref.invalidate(messagesProvider((accountId: accountId, conversationId: conv.id)));
          },
        ),
      ),
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
    );
  }

  void _openAuthSwitcher(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AuthPage(allowCancel: true)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(uiPrefsProvider);
    final tokens = ref.watch(activeThemeTokensProvider);
    final s = ref.watch(stringsProvider);
    final accountsAsync = ref.watch(accountsProvider);
    final convsAsync = ref.watch(conversationsProvider);
    final selectedFolder = ref.watch(selectedFolderProvider);
    final selectedConvId = ref.watch(selectedConversationIdProvider);
    final routeAsync = ref.watch(routeStatusProvider);
    final activeAccountId = ref.watch(activeAccountIdProvider) ?? '';

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isDesktop = width >= 1000;
        final isMobile = width < 600;

        final accounts = accountsAsync.valueOrNull ?? const <AccountSummary>[];
        final allConvs = convsAsync.valueOrNull ?? const <ConversationSummary>[];
        final filteredConvs = switch (selectedFolder) {
          'dm' => allConvs.where((c) => !c.isGroup).toList(),
          'group' => allConvs.where((c) => c.isGroup).toList(),
          _ => allConvs,
        };
        final activeConv = allConvs.where((c) => c.id == selectedConvId).firstOrNull ??
            (filteredConvs.isNotEmpty ? filteredConvs.first : null);

        final sidebar = _buildConversationPane(
          context: context,
          prefs: prefs,
          tokens: tokens,
          s: s,
          activeAccountId: activeAccountId,
          conversations: filteredConvs,
          selectedFolder: selectedFolder,
          activeConvId: activeConv?.id,
          isMobile: isMobile,
        );

        final chatStage = activeConv == null
            ? Center(
                child: MiuixText(
                  s.t('home.emptyPrompt'),
                  style: TextStyle(color: tokens.textSecondary),
                ),
              )
            : _buildChatStage(
                context: context,
                prefs: prefs,
                tokens: tokens,
                s: s,
                accountId: activeAccountId,
                conv: activeConv,
                liveRoute: routeAsync.valueOrNull ?? activeConv.routeStatus,
                isMobile: isMobile,
              );

        if (isMobile) {
          return MiuixScaffold(
            containerColor: tokens.surfaceBgPrimary,
            content: (padding) => Padding(
              padding: padding,
              child: _mobileInChat ? chatStage : sidebar,
            ),
          );
        }

        return MiuixScaffold(
          containerColor: tokens.surfaceBgPrimary,
          content: (padding) => Padding(
            padding: padding,
            child: Row(
              children: [
                if (isDesktop)
                  _buildDesktopRail(
                    context: context,
                    tokens: tokens,
                    s: s,
                    accounts: accounts,
                    activeAccountId: activeAccountId,
                  ),
                SizedBox(
                  width: 310,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: tokens.surfaceBgSidebar,
                      border: Border(right: BorderSide(color: tokens.borderSubtle)),
                    ),
                    child: sidebar,
                  ),
                ),
                Expanded(child: chatStage),
                if (isDesktop && _showDetailsPanel && activeConv != null)
                  SizedBox(
                    width: 290,
                    child: _buildDetailPanel(context, prefs, tokens, s, activeAccountId, activeConv),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDesktopRail({
    required BuildContext context,
    required EchoThemeTokens tokens,
    required EchoStrings s,
    required List<AccountSummary> accounts,
    required String activeAccountId,
  }) {
    return Container(
      width: 68,
      decoration: BoxDecoration(
        color: tokens.surfaceBgPrimary,
        border: Border(right: BorderSide(color: tokens.borderSubtle)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 16),
          for (final acc in accounts)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Tooltip(
                message: acc.accountId,
                child: MiuixIconButton(
                  backgroundColor: acc.accountId == activeAccountId
                      ? tokens.accentPrimary.withValues(alpha: 0.25)
                      : null,
                  onPressed: () {
                    ref.read(activeAccountIdProvider.notifier).state = acc.accountId;
                    ref.read(selectedConversationIdProvider.notifier).state = null;
                  },
                  child: MiuixText(
                    acc.displayName.substring(0, 1).toUpperCase(),
                    style: TextStyle(color: tokens.textPrimary, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          Tooltip(
            message: s.t('home.addAccountTooltip'),
            child: MiuixIconButton(
              onPressed: () => _openAuthSwitcher(context),
              child: Icon(Icons.person_add_alt_1_outlined, color: tokens.textSecondary),
            ),
          ),
          const Spacer(),
          Tooltip(
            message: s.t('home.topologyTooltip'),
            child: MiuixIconButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const TopologySettingsPage()),
              ),
              child: Icon(Icons.hub_outlined, color: tokens.textSecondary),
            ),
          ),
          const SizedBox(height: 8),
          Tooltip(
            message: s.t('home.devicesTooltip'),
            child: MiuixIconButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => DevicesPage(accountId: activeAccountId),
                ),
              ),
              child: Icon(Icons.devices_outlined, color: tokens.textSecondary),
            ),
          ),
          const SizedBox(height: 8),
          Tooltip(
            message: s.t('home.settingsTooltip'),
            child: MiuixIconButton(
              onPressed: () => _openSettings(context),
              child: Icon(Icons.settings_outlined, color: tokens.textSecondary),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildConversationPane({
    required BuildContext context,
    required UiPreferences prefs,
    required EchoThemeTokens tokens,
    required EchoStrings s,
    required String activeAccountId,
    required List<ConversationSummary> conversations,
    required String selectedFolder,
    required String? activeConvId,
    required bool isMobile,
  }) {
    final folderLabels = [
      s.t('folder.all'),
      s.t('folder.dm'),
      s.t('folder.group'),
    ];
    final folderIndex = _folderIds.indexOf(selectedFolder).clamp(0, _folderIds.length - 1);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MiuixText(s.t('app.title'), style: MiuixTheme.of(context).textStyles.title4),
                    MiuixText(
                      activeAccountId,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: tokens.textSecondary, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Tooltip(
                message: s.t('home.syncTooltip'),
                child: MiuixIconButton(
                  onPressed: () => unawaited(_syncIncomingMessages()),
                  child: Icon(Icons.sync, color: tokens.textSecondary, size: 19),
                ),
              ),
              Tooltip(
                message: s.t('home.newConvTooltip'),
                child: MiuixIconButton(
                  onPressed: () =>
                      _openCreateConversationDialog(context, activeAccountId, tokens, s),
                  child: Icon(Icons.add_comment_outlined, color: tokens.accentPrimary, size: 20),
                ),
              ),
              if (isMobile) ...[
                MiuixIconButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const TopologySettingsPage()),
                  ),
                  child: Icon(Icons.hub_outlined, color: tokens.textSecondary, size: 20),
                ),
                MiuixIconButton(
                  onPressed: () => _openSettings(context),
                  child: Icon(Icons.settings_outlined, color: tokens.textSecondary, size: 20),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: MiuixTabRow(
            tabs: folderLabels,
            selectedTabIndex: folderIndex,
            onTabSelected: (i) =>
                ref.read(selectedFolderProvider.notifier).state = _folderIds[i],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: ListView.builder(
            itemCount: conversations.length,
            itemBuilder: (ctx, idx) {
              final conv = conversations[idx];
              final selected = conv.id == activeConvId;
              return InkWell(
                onTap: () {
                  ref.read(selectedConversationIdProvider.notifier).state = conv.id;
                  if (isMobile) setState(() => _mobileInChat = true);
                },
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: selected
                        ? tokens.accentPrimary.withValues(alpha: 0.16)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(prefs.componentCornerRadius * 0.85),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MiuixText(
                        conv.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      MiuixText(
                        conv.lastPreview,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: tokens.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildChatStage({
    required BuildContext context,
    required UiPreferences prefs,
    required EchoThemeTokens tokens,
    required EchoStrings s,
    required String accountId,
    required ConversationSummary conv,
    required RouteStatusView liveRoute,
    required bool isMobile,
  }) {
    final msgsAsync = ref.watch(messagesProvider((accountId: accountId, conversationId: conv.id)));

    return Column(
      children: [
        EchoGlassSurface(
          prefs: prefs,
          tokens: tokens,
          margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              if (isMobile)
                MiuixIconButton(
                  onPressed: () => setState(() => _mobileInChat = false),
                  child: const Icon(Icons.arrow_back),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MiuixText(
                      conv.title,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        RouteStatusBadge(
                          status: liveRoute,
                          tokens: tokens,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(builder: (_) => const TopologySettingsPage()),
                          ),
                        ),
                        CryptoPolicyBadge(
                          policy: conv.cryptoPolicy,
                          tokens: tokens,
                          onTap: () => _openCryptoQuiz(context, accountId, conv, tokens),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (!isMobile)
                MiuixIconButton(
                  onPressed: () => setState(() => _showDetailsPanel = !_showDetailsPanel),
                  child: Icon(Icons.info_outline, color: tokens.textSecondary),
                ),
            ],
          ),
        ),
        Expanded(
          child: msgsAsync.when(
            data: (messages) => CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.all(16),
                  sliver: SliverList.builder(
                    itemCount: messages.length,
                    findChildIndexCallback: (key) {
                      if (key is ValueKey<String>) {
                        final idx = messages.indexWhere((m) => m.msgId == key.value);
                        return idx == -1 ? null : idx;
                      }
                      return null;
                    },
                    itemBuilder: (ctx, idx) {
                      final m = messages[idx];
                      return RepaintBoundary(
                        key: ValueKey<String>(m.msgId),
                        child: _buildMessageBubble(ctx, prefs, s, m, tokens, accountId, conv.id),
                      );
                    },
                  ),
                ),
              ],
            ),
            loading: () => const Center(child: MiuixLinearProgressIndicator()),
            error: (e, _) => Center(child: MiuixText(s.t('home.loadFailed', {'error': '$e'}))),
          ),
        ),
        if (_sendError != null)
          Container(
            margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: tokens.accentDanger.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tokens.accentDanger.withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: MiuixText(
                    s.t('home.sendFailed', {'error': _sendError!}),
                    style: TextStyle(color: tokens.accentDanger, fontSize: 12),
                  ),
                ),
                MiuixIconButton(
                  onPressed: () => setState(() => _sendError = null),
                  child: Icon(Icons.close, size: 16, color: tokens.accentDanger),
                ),
              ],
            ),
          ),
        EchoGlassSurface(
          prefs: prefs,
          tokens: tokens,
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Expanded(
                child: MiuixTextField(
                  controller: _composerController,
                  label: s.t('home.composerHint'),
                  useLabelAsPlaceholder: true,
                  singleLine: true,
                  onSubmitted: (_) => _sendMessage(accountId, conv.id),
                ),
              ),
              const SizedBox(width: 10),
              MiuixTextButton(
                _sending ? s.t('home.msgSending') : s.t('common.send'),
                colors: MiuixButtonDefaults.buttonColorsPrimary(context),
                onPressed: _sending ? null : () => _sendMessage(accountId, conv.id),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMessageBubble(
    BuildContext context,
    UiPreferences prefs,
    EchoStrings s,
    MessageView msg,
    EchoThemeTokens tokens,
    String accountId,
    String convId,
  ) {
    if (msg.isSystemAlert) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: tokens.accentDanger.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(prefs.componentCornerRadius * 0.75),
          border: Border.all(color: tokens.accentDanger.withValues(alpha: 0.45)),
        ),
        child: MiuixText(
          msg.body,
          style: TextStyle(color: tokens.accentDanger, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      );
    }

    return Align(
      alignment: msg.isOutgoing ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: msg.isOutgoing ? tokens.bubbleOutgoingColor : tokens.bubbleIncomingColor,
          gradient: msg.isOutgoing ? tokens.bubbleOutgoingGradient : null,
          borderRadius: BorderRadius.circular(prefs.componentCornerRadius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!msg.isOutgoing)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: MiuixText(
                  msg.senderName,
                  style: TextStyle(
                    color: tokens.accentPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            MiuixText(
              msg.body,
              style: TextStyle(
                color: msg.isOutgoing ? Colors.white : tokens.textPrimary,
                fontSize: 14,
              ),
            ),
            if (msg.wasmCardJson != null) ...[
              const SizedBox(height: 8),
              WasmCardRenderer(
                rawJson: msg.wasmCardJson!,
                api: ref.read(echoApiProvider),
                accountId: accountId,
                onAction: (actionId) async {
                  await ref.read(echoApiProvider).invokeWasmModAction('org.echo.mod.card', actionId);
                  ref.invalidate(messagesProvider((accountId: accountId, conversationId: convId)));
                },
              ),
            ],
            if (msg.isOutgoing) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.bottomRight,
                child: MiuixText(
                  msg.delivered ? s.t('home.msgStored') : s.t('home.msgSending'),
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.72), fontSize: 10),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDetailPanel(
    BuildContext context,
    UiPreferences prefs,
    EchoThemeTokens tokens,
    EchoStrings s,
    String accountId,
    ConversationSummary conv,
  ) {
    final cost = conv.cryptoPolicy.estimateCost();
    return Container(
      decoration: BoxDecoration(
        color: tokens.surfaceBgSidebar,
        border: Border(left: BorderSide(color: tokens.borderSubtle)),
      ),
      padding: const EdgeInsets.all(14),
      child: ListView(
        children: [
          MiuixText(s.t('home.detailTitle'), style: MiuixTheme.of(context).textStyles.title4),
          const SizedBox(height: 12),
          EchoGlassSurface(
            prefs: prefs,
            tokens: tokens,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MiuixText(
                  s.t('home.detailCryptoTitle'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                MiuixText(cost.badgeSummary, style: TextStyle(color: tokens.accentPqcBadge)),
                const SizedBox(height: 4),
                MiuixText(
                  s.t('home.detailCryptoStats', {
                    'handshakeKb': (cost.handshakeBytes / 1024).toStringAsFixed(1),
                    'tagBytes': cost.messageOverheadBytes,
                  }),
                  style: TextStyle(color: tokens.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 10),
                MiuixTextButton(
                  s.t('home.detailCryptoEdit'),
                  onPressed: () => _openCryptoQuiz(context, accountId, conv, tokens),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          EchoGlassSurface(
            prefs: prefs,
            tokens: tokens,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MiuixText(
                  s.t('home.detailRouteTitle'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                MiuixText(conv.routeStatus.badgeLabel),
                const SizedBox(height: 4),
                MiuixText(
                  conv.routeStatus.pathHops.join(' -> '),
                  style: TextStyle(color: tokens.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
