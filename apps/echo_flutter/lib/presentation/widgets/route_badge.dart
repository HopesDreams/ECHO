import 'package:flutter/material.dart';
import 'package:flutter_miuix/miuix.dart';

import '../../application/models.dart';
import '../theme/echo_theme_tokens.dart';

/// Interactive route status pill (`直连` / `多跳 ×N` / `树状` / `网树混合` / `节点中继` / `离线信箱`).
class RouteStatusBadge extends StatelessWidget {
  const RouteStatusBadge({
    super.key,
    required this.status,
    required this.tokens,
    this.onTap,
  });

  final RouteStatusView status;
  final EchoThemeTokens tokens;
  final VoidCallback? onTap;

  Color get _badgeColor => switch (status.badgeKind) {
        LinkBadgeKind.direct => tokens.routeDirect,
        LinkBadgeKind.mesh => tokens.routeMesh,
        LinkBadgeKind.tree => tokens.routeTree,
        LinkBadgeKind.hybrid => tokens.routeMesh,
        LinkBadgeKind.homeRelay => tokens.routeRelay,
        LinkBadgeKind.offlineMailbox => tokens.routeOffline,
      };

  @override
  Widget build(BuildContext context) {
    final c = _badgeColor;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.withValues(alpha: 0.45)),
        ),
        child: MiuixText(
          status.badgeKind == LinkBadgeKind.direct && status.hopCount == 0
              ? '本地加密金库'
              : status.badgeKind == LinkBadgeKind.offlineMailbox || status.rttMs <= 0
                  ? status.badgeLabel
                  : '${status.badgeLabel} · ${status.rttMs}ms',
          style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// Interactive multi-select crypto policy summary pill (`标准抗量子 · 2-KEM · 2-SIG · 1-AEAD`).
class CryptoPolicyBadge extends StatelessWidget {
  const CryptoPolicyBadge({
    super.key,
    required this.policy,
    required this.tokens,
    this.onTap,
  });

  final MultiSelectPolicyView policy;
  final EchoThemeTokens tokens;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cost = policy.estimateCost();
    final c = switch (cost.securityTier) {
      SecurityTierView.classicalOnly => tokens.accentDanger,
      SecurityTierView.standardPqcHybrid => tokens.accentPqcBadge,
      SecurityTierView.multiHeterogeneousPqc => tokens.accentPrimary,
    };
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.withValues(alpha: 0.45)),
        ),
        child: MiuixText(
          cost.badgeSummary,
          style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
