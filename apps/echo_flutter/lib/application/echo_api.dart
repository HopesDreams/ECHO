import 'dart:typed_data';

import 'models.dart';

/// Production backend boundary between Flutter UI (`presentation/` + `application/`)
/// and the native Rust library `libecho_bridge` via `dart:ffi`.
///
/// SECURITY INVARIANT: No method in this contract ever returns private keys, raw session tokens,
/// or SQLCipher master keys.
abstract interface class EchoApi {
  /// Lists locally registered non-secret account profiles discovered on disk.
  Future<List<AccountSummary>> listKnownAccounts();

  /// Authenticates an existing federated account via OPAQUE zero-knowledge login and unlocks its SQLCipher vault.
  Future<AccountSummary> loginOpaque({
    required String accountId,
    required String password,
  });

  /// Registers a new account via OPAQUE + BIP-39 + SQLCipher and returns its 24-word recovery mnemonic.
  Future<RegistrationResult> registerAccount({
    required String username,
    required String nodeHost,
    required String password,
    String? emailOtp,
  });

  /// Recovers an account when all old devices are offline using password + 24-word mnemonic.
  Future<AccountSummary> recoverWithMnemonic({
    required String accountId,
    required String password,
    required String mnemonic24,
  });

  /// Pairs this device by scanning/pasting an existing device's ephemeral QR pairing URI.
  Future<AccountSummary> pairWithQrUri(String qrUri);

  /// Logs out an account locally and wipes its in-memory session state.
  Future<void> logoutAccount(String accountId);

  /// Lists currently unlocked accounts in memory.
  Future<List<AccountSummary>> listAccounts();

  /// Lists conversations for `accountId`.
  Future<List<ConversationSummary>> listConversations(String accountId);

  /// Creates a new 1v1 or group encrypted conversation.
  Future<ConversationSummary> createConversation({
    required String accountId,
    required String peerId,
    required String title,
    required bool isGroup,
  });

  /// Fetches persisted decrypted messages from SQLCipher for the active conversation.
  Future<List<MessageView>> listMessages(String accountId, String conversationId);

  /// Sends an encrypted text message through `libecho_bridge` -> `echo-crypto` -> `echo-server` -> SQLCipher.
  Future<MessageView> sendText(String accountId, String conversationId, String text);

  /// Pulls sealed E2EE envelopes from `echo-server`, decrypts & verifies signatures, persists to SQLCipher,
  /// and acknowledges on the server. Returns the count of newly imported messages.
  Future<int> syncMessages(String accountId);

  /// Updates the four-dimensional multi-select crypto policy for a conversation.
  Future<void> updateConversationPolicy(
    String accountId,
    String conversationId,
    MultiSelectPolicyView policy, {
    required bool dualSignedApproved,
  });

  /// Returns current adaptive overlay routing status and active topology policy.
  Future<RouteStatusView> getRouteStatus();

  /// Updates user-selected [TopologyPolicyMode].
  Future<void> setTopologyPolicy(TopologyPolicyMode mode, {int maxHops = 4});

  /// Updates user-selected [PowerMeshPolicyTier].
  Future<void> setPowerPolicy(PowerMeshPolicyTier tier);

  /// Lists registered devices for the active account.
  Future<List<DeviceSummary>> listDevices(String accountId);

  /// Revokes a remote device.
  Future<void> revokeDevice(String accountId, String deviceId);

  /// Generates an ephemeral QR pairing offer URI.
  Future<String> createQrPairingOffer(String accountId);

  /// Reads decrypted media chunk bytes directly as raw bytes (never Base64).
  Future<Uint8List> readDecryptedChunk(String accountId, String chunkRef);

  /// Validates an `.echotheme.json` document on the Rust side before applying.
  Future<void> validateThemeJson(String rawJson);

  /// Dispatches a slash command or interactive button action to a sandboxed WASM mod.
  Future<String> invokeWasmModAction(String modId, String actionId);

  /// Stream of live route status updates pushed from Rust `libecho_bridge`.
  Stream<RouteStatusView> watchRouteStatus();
}
