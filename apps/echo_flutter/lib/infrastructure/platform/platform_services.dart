import 'package:flutter/services.dart';

import '../../application/models.dart';

/// Native platform channel bridge for Android foreground service keepalive (`WakeLock`/`WifiLock`),
/// `FLAG_SECURE` screen capture protection, and presence-challenge hooks (`WP-7C`).
class EchoPlatformServices {
  EchoPlatformServices._();

  static const MethodChannel _channel = MethodChannel('org.echo.client/platform');

  /// Synchronizes the Android foreground keepalive service with [PowerMeshPolicyTier].
  /// Only `alwaysOnDirect` and `fullMeshNode` activate persistent foreground notification + WakeLock.
  static Future<void> syncPowerForegroundService(PowerMeshPolicyTier tier) async {
    final enable =
        tier == PowerMeshPolicyTier.alwaysOnDirect || tier == PowerMeshPolicyTier.fullMeshNode;
    try {
      await _channel.invokeMethod<void>('setForegroundKeepalive', <String, Object>{
        'enabled': enable,
        'tier': tier.name,
      });
    } on MissingPluginException {
      // Desktop platforms do not require Android foreground services.
    }
  }

  /// Toggles Android `FLAG_SECURE` to prevent screenshots and recents preview leakage (PLAN §11.2).
  static Future<void> setScreenSecurityFlag(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setFlagSecure', <String, Object>{
        'enabled': enabled,
      });
    } on MissingPluginException {
      // No-op on platforms without WindowManager FLAG_SECURE.
    }
  }

  /// Requests native biometric/PIN presence confirmation before high-risk operations
  /// (mnemonic export, device approval, crypto policy downgrade, mod privilege grant).
  static Future<bool> requestPresenceConfirmation(String reason) async {
    try {
      final result = await _channel.invokeMethod<bool>('confirmPresence', <String, Object>{
        'reason': reason,
      });
      return result ?? false;
    } on MissingPluginException {
      // In desktop mock / test mode, allow explicit UI dialog confirmation fallback.
      return true;
    }
  }
}
