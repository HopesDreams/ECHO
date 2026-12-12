import 'dart:async';
import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io' show Directory, File, Platform;
import 'dart:isolate';
import 'dart:typed_data';

import '../../application/echo_api.dart';
import '../../application/models.dart';

typedef _AllocNative = ffi.Pointer<ffi.Uint8> Function(ffi.Size len);
typedef _AllocDart = ffi.Pointer<ffi.Uint8> Function(int len);

typedef _FreeBytesNative = ffi.Void Function(ffi.Pointer<ffi.Uint8> ptr, ffi.Size len);
typedef _FreeBytesDart = void Function(ffi.Pointer<ffi.Uint8> ptr, int len);

typedef _InitBytesNative = ffi.Int32 Function(ffi.Pointer<ffi.Uint8> ptr, ffi.Size len);
typedef _InitBytesDart = int Function(ffi.Pointer<ffi.Uint8> ptr, int len);

typedef _InvokeBytesNative = ffi.Pointer<ffi.Uint8> Function(
  ffi.Pointer<ffi.Uint8> ptr,
  ffi.Size len,
);
typedef _InvokeBytesDart = ffi.Pointer<ffi.Uint8> Function(
  ffi.Pointer<ffi.Uint8> ptr,
  int len,
);

typedef _ReadChunkBytesNative = ffi.Pointer<ffi.Uint8> Function(
  ffi.Pointer<ffi.Uint8> accPtr,
  ffi.Size accLen,
  ffi.Pointer<ffi.Uint8> chunkPtr,
  ffi.Size chunkLen,
);
typedef _ReadChunkBytesDart = ffi.Pointer<ffi.Uint8> Function(
  ffi.Pointer<ffi.Uint8> accPtr,
  int accLen,
  ffi.Pointer<ffi.Uint8> chunkPtr,
  int chunkLen,
);

/// Top-level entry point for the dedicated background Dart worker [Isolate] that executes
/// all `libecho_bridge` FFI calls (Argon2id, OPAQUE, SQLCipher, and TCP `EchoFrameV2` I/O)
/// completely off the Flutter UI / GTK main thread.
void _bridgeWorkerMain(List<Object?> bootstrap) {
  final initReplyPort = bootstrap[0]! as SendPort;
  final explicitLibPath = bootstrap[1] as String?;
  final dataRootPath = bootstrap[2]! as String;
  final exeDir = bootstrap[3]! as String;
  final cwdPath = bootstrap[4]! as String;

  final ffi.DynamicLibrary lib;
  try {
    lib = _openBridgeLibrary(explicitLibPath, exeDir: exeDir, cwdPath: cwdPath);
  } on Object catch (e) {
    initReplyPort.send(<Object?>[false, e.toString()]);
    return;
  }

  final alloc = lib.lookupFunction<_AllocNative, _AllocDart>('echo_bridge_alloc');
  final freeBytes = lib.lookupFunction<_FreeBytesNative, _FreeBytesDart>('echo_bridge_free_bytes');
  final initBytes = lib.lookupFunction<_InitBytesNative, _InitBytesDart>('echo_bridge_init_bytes');
  final invokeBytes =
      lib.lookupFunction<_InvokeBytesNative, _InvokeBytesDart>('echo_bridge_invoke_bytes');
  final readChunkBytes = lib.lookupFunction<_ReadChunkBytesNative, _ReadChunkBytesDart>(
    'echo_bridge_read_chunk_bytes',
  );

  // Initialize the Rust ProductionEngine on the background worker thread
  try {
    final bytes = utf8.encode(dataRootPath);
    final ptr = alloc(bytes.length);
    if (ptr == ffi.nullptr) {
      throw StateError('echo_bridge_alloc failed');
    }
    try {
      ptr.asTypedList(bytes.length).setAll(0, bytes);
      final status = initBytes(ptr, bytes.length);
      if (status != 0) {
        throw StateError('echo_bridge_init_bytes failed with EchoStatus=$status');
      }
    } finally {
      freeBytes(ptr, bytes.length);
    }
  } on Object catch (e) {
    initReplyPort.send(<Object?>[false, e.toString()]);
    return;
  }

  final commandPort = ReceivePort();
  initReplyPort.send(<Object?>[true, commandPort.sendPort]);

  commandPort.listen((dynamic message) {
    if (message == null) {
      commandPort.close();
      return;
    }
    final req = message as List<Object?>;
    final kind = req[0]! as String;
    final replyPort = req[1]! as SendPort;

    if (kind == 'invoke') {
      final jsonStr = req[2]! as String;
      try {
        final reqBytes = utf8.encode(jsonStr);
        final reqPtr = alloc(reqBytes.length);
        if (reqPtr == ffi.nullptr) {
          throw StateError('echo_bridge_alloc returned null');
        }
        ffi.Pointer<ffi.Uint8> respPtr = ffi.nullptr;
        var respTotalLen = 0;
        try {
          reqPtr.asTypedList(reqBytes.length).setAll(0, reqBytes);
          respPtr = invokeBytes(reqPtr, reqBytes.length);
          if (respPtr == ffi.nullptr) {
            throw StateError('echo_bridge_invoke_bytes returned null');
          }
          final bodyLen = respPtr.cast<ffi.Uint32>().value;
          respTotalLen = 4 + bodyLen;
          final copy = Uint8List.fromList(respPtr.asTypedList(respTotalLen).sublist(4));
          final respStr = utf8.decode(copy);
          replyPort.send(<Object?>[true, respStr]);
        } finally {
          freeBytes(reqPtr, reqBytes.length);
          if (respPtr != ffi.nullptr && respTotalLen > 0) {
            freeBytes(respPtr, respTotalLen);
          }
        }
      } on Object catch (e) {
        replyPort.send(<Object?>[false, e.toString()]);
      }
    } else if (kind == 'read_chunk') {
      final accountId = req[2]! as String;
      final chunkRef = req[3]! as String;
      try {
        final accBytes = utf8.encode(accountId);
        final chunkBytes = utf8.encode(chunkRef);
        final accPtr = alloc(accBytes.length);
        final chunkPtr = alloc(chunkBytes.length);
        ffi.Pointer<ffi.Uint8> outPtr = ffi.nullptr;
        var outTotal = 0;
        try {
          accPtr.asTypedList(accBytes.length).setAll(0, accBytes);
          chunkPtr.asTypedList(chunkBytes.length).setAll(0, chunkBytes);
          outPtr = readChunkBytes(accPtr, accBytes.length, chunkPtr, chunkBytes.length);
          if (outPtr == ffi.nullptr) {
            replyPort.send(<Object?>[true, Uint8List(0)]);
          } else {
            final len = outPtr.cast<ffi.Uint32>().value;
            outTotal = 4 + len;
            final data = Uint8List.fromList(outPtr.asTypedList(outTotal).sublist(4));
            replyPort.send(<Object?>[true, data]);
          }
        } finally {
          freeBytes(accPtr, accBytes.length);
          freeBytes(chunkPtr, chunkBytes.length);
          if (outPtr != ffi.nullptr && outTotal > 0) {
            freeBytes(outPtr, outTotal);
          }
        }
      } on Object catch (e) {
        replyPort.send(<Object?>[false, e.toString()]);
      }
    }
  });
}

ffi.DynamicLibrary _openBridgeLibrary(
  String? explicitPath, {
  required String exeDir,
  required String cwdPath,
}) {
  if (explicitPath != null && explicitPath.isNotEmpty) {
    return ffi.DynamicLibrary.open(explicitPath);
  }
  final candidates = <String>[];
  if (Platform.isLinux) {
    candidates.addAll([
      '$exeDir/lib/libecho_bridge.so',
      '$exeDir/libecho_bridge.so',
      '$cwdPath/../../target/release/libecho_bridge.so',
      '$cwdPath/target/release/libecho_bridge.so',
      'libecho_bridge.so',
    ]);
  } else if (Platform.isWindows) {
    candidates.addAll([
      '$exeDir\\echo_bridge.dll',
      '$cwdPath\\..\\..\\target\\release\\echo_bridge.dll',
      'echo_bridge.dll',
    ]);
  } else if (Platform.isAndroid) {
    candidates.add('libecho_bridge.so');
  } else if (Platform.isMacOS) {
    candidates.addAll(['$exeDir/../Frameworks/libecho_bridge.dylib', 'libecho_bridge.dylib']);
  }

  Object? lastError;
  for (final path in candidates) {
    try {
      if (path.contains('/') || path.contains('\\')) {
        if (!File(path).existsSync()) continue;
      }
      return ffi.DynamicLibrary.open(path);
    } on Object catch (e) {
      lastError = e;
    }
  }
  throw StateError(
    '无法加载原生核心库 libecho_bridge（已尝试 $candidates）。请先编译 Rust 动态库。错误：$lastError',
  );
}

/// Production non-blocking `dart:ffi` adapter binding [EchoApi] to `libecho_bridge`
/// via a dedicated background worker [Isolate].
///
/// Zero mock/demo data and zero UI-thread blocking: every OPAQUE handshake, Argon2id KDF,
/// SQLCipher query, cascaded AEAD seal, and `EchoFrameV2` TCP RPC executes on the worker isolate.
class RealEchoBridgeApi implements EchoApi {
  RealEchoBridgeApi({String? bridgeLibraryPath, String? dataRootPath})
      : _bridgeLibraryPath = (bridgeLibraryPath != null && bridgeLibraryPath.isNotEmpty)
            ? bridgeLibraryPath
            : null,
        _dataRootPath = dataRootPath ?? _defaultDataRoot();

  final String? _bridgeLibraryPath;
  final String _dataRootPath;

  Future<SendPort>? _workerPortFuture;
  Isolate? _workerIsolate;
  bool _disposed = false;

  final _routeStream = StreamController<RouteStatusView>.broadcast();

  static String _defaultDataRoot() {
    final env = Platform.environment;
    if (Platform.isWindows) {
      final base = env['LOCALAPPDATA'] ?? env['APPDATA'] ?? Directory.systemTemp.path;
      return '$base\\echo';
    }
    final xdg = env['XDG_DATA_HOME'];
    if (xdg != null && xdg.isNotEmpty) return '$xdg/echo';
    final home = env['HOME'];
    if (home != null && home.isNotEmpty) return '$home/.local/share/echo';
    return '${Directory.systemTemp.path}/echo';
  }

  Future<SendPort> _ensureWorker() {
    if (_disposed) {
      return Future<SendPort>.error(StateError('RealEchoBridgeApi has been disposed'));
    }
    return _workerPortFuture ??= _spawnWorker();
  }

  Future<SendPort> _spawnWorker() async {
    final initPort = ReceivePort();
    try {
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      final cwdPath = Directory.current.path;
      _workerIsolate = await Isolate.spawn<List<Object?>>(
        _bridgeWorkerMain,
        <Object?>[
          initPort.sendPort,
          _bridgeLibraryPath,
          _dataRootPath,
          exeDir,
          cwdPath,
        ],
        debugName: 'echo-bridge-ffi-worker',
      );
      final response = await initPort.first as List<Object?>;
      final ok = response[0]! as bool;
      if (!ok) {
        throw StateError((response[1] as String?) ?? 'Failed to initialize libecho_bridge worker');
      }
      return response[1]! as SendPort;
    } on Object {
      _workerPortFuture = null;
      _workerIsolate?.kill(priority: Isolate.immediate);
      _workerIsolate = null;
      rethrow;
    } finally {
      initPort.close();
    }
  }

  Future<dynamic> _invoke(Map<String, dynamic> payload) async {
    final sendPort = await _ensureWorker();
    final replyPort = ReceivePort();
    try {
      sendPort.send(<Object?>['invoke', replyPort.sendPort, jsonEncode(payload)]);
      final response = await replyPort.first as List<Object?>;
      final ok = response[0]! as bool;
      if (!ok) {
        throw StateError((response[1] as String?) ?? 'Rust bridge worker error');
      }
      final decoded = jsonDecode(response[1]! as String) as Map<String, dynamic>;
      if (decoded['ok'] != true) {
        throw StateError((decoded['error'] as String?) ?? 'Rust bridge error');
      }
      return decoded['data'];
    } finally {
      replyPort.close();
    }
  }

  AccountSummary _parseAccount(Map<String, dynamic> m) => AccountSummary(
        accountId: m['account_id'] as String,
        displayName: m['display_name'] as String,
        deviceId: m['device_id'] as String,
        nodeHost: m['node_host'] as String,
      );

  RouteStatusView _parseRouteStatus(Map<String, dynamic> m) {
    final badgeStr = m['badge_kind'] as String? ?? 'direct';
    final badge = switch (badgeStr) {
      'mesh' => LinkBadgeKind.mesh,
      'tree' => LinkBadgeKind.tree,
      'hybrid' => LinkBadgeKind.hybrid,
      'homeRelay' => LinkBadgeKind.homeRelay,
      'offlineMailbox' => LinkBadgeKind.offlineMailbox,
      _ => LinkBadgeKind.direct,
    };
    return RouteStatusView(
      badgeKind: badge,
      hopCount: (m['hop_count'] as num?)?.toInt() ?? 1,
      rttMs: (m['rtt_ms'] as num?)?.toInt() ?? 12,
      pathHops: (m['path_hops'] as List<dynamic>? ?? const []).cast<String>(),
      natType: m['nat_type'] as String? ?? 'Unknown',
      ipv6Available: m['ipv6_available'] as bool? ?? false,
      clusterId: m['cluster_id'] as String? ?? 'local-cluster',
      isClusterGateway: m['is_cluster_gateway'] as bool? ?? false,
      treeRole: m['tree_role'] as String? ?? '直连节点',
      forwardedBytes: (m['forwarded_bytes'] as num?)?.toInt() ?? 0,
    );
  }

  MultiSelectPolicyView _parsePolicy(Map<String, dynamic> m) => MultiSelectPolicyView(
        kemAlgs: (m['kem_algs'] as List<dynamic>).map((e) => (e as num).toInt()).toList(),
        sigAlgs: (m['sig_algs'] as List<dynamic>).map((e) => (e as num).toInt()).toList(),
        aeadAlgs: (m['aead_algs'] as List<dynamic>).map((e) => (e as num).toInt()).toList(),
        kdfAlgs: (m['kdf_algs'] as List<dynamic>).map((e) => (e as num).toInt()).toList(),
      );

  ConversationSummary _parseConversation(Map<String, dynamic> m) => ConversationSummary(
        id: m['id'] as String,
        title: m['title'] as String,
        folder: m['folder'] as String,
        isGroup: m['is_group'] as bool,
        lastPreview: m['last_preview'] as String,
        unreadCount: (m['unread_count'] as num?)?.toInt() ?? 0,
        pinned: m['pinned'] as bool? ?? false,
        routeStatus: _parseRouteStatus(m['route_status'] as Map<String, dynamic>),
        cryptoPolicy: _parsePolicy(m['crypto_policy'] as Map<String, dynamic>),
      );

  MessageView _parseMessage(Map<String, dynamic> m) => MessageView(
        msgId: m['msg_id'] as String,
        conversationId: m['conversation_id'] as String,
        senderUid: m['sender_uid'] as String,
        senderName: m['sender_name'] as String,
        isOutgoing: m['is_outgoing'] as bool,
        body: m['body'] as String,
        sentAtMs: (m['sent_at_ms'] as num).toInt(),
        delivered: m['delivered'] as bool? ?? true,
        isSystemAlert: m['is_system_alert'] as bool? ?? false,
      );

  DeviceSummary _parseDevice(Map<String, dynamic> m) => DeviceSummary(
        deviceId: m['device_id'] as String,
        deviceName: m['device_name'] as String,
        platform: m['platform'] as String,
        routeBadge: m['route_badge'] as String,
        isCurrent: m['is_current'] as bool,
        fingerprint: m['fingerprint'] as String,
        lastSeenLabel: m['last_seen_label'] as String,
      );

  @override
  Future<List<AccountSummary>> listKnownAccounts() async {
    final data = await _invoke({'op': 'list_known_accounts'}) as List<dynamic>;
    return data.cast<Map<String, dynamic>>().map(_parseAccount).toList();
  }

  @override
  Future<AccountSummary> loginOpaque({
    required String accountId,
    required String password,
  }) async {
    final data = await _invoke({
      'op': 'login_opaque',
      'account_id': accountId,
      'password': password,
    }) as Map<String, dynamic>;
    return _parseAccount(data);
  }

  @override
  Future<RegistrationResult> registerAccount({
    required String username,
    required String nodeHost,
    required String password,
    String? emailOtp,
  }) async {
    final data = await _invoke({
      'op': 'register_account',
      'username': username,
      'node_host': nodeHost,
      'password': password,
      'email_otp': ?emailOtp,
    }) as Map<String, dynamic>;
    return RegistrationResult(
      account: _parseAccount(data['account'] as Map<String, dynamic>),
      mnemonic24Words: (data['mnemonic24_words'] as List<dynamic>).cast<String>(),
    );
  }

  @override
  Future<AccountSummary> recoverWithMnemonic({
    required String accountId,
    required String password,
    required String mnemonic24,
  }) async {
    final data = await _invoke({
      'op': 'recover_with_mnemonic',
      'account_id': accountId,
      'password': password,
      'mnemonic24': mnemonic24,
    }) as Map<String, dynamic>;
    return _parseAccount(data);
  }

  @override
  Future<AccountSummary> pairWithQrUri(String qrUri) async {
    final data = await _invoke({'op': 'pair_with_qr_uri', 'qr_uri': qrUri}) as Map<String, dynamic>;
    return _parseAccount(data);
  }

  @override
  Future<void> logoutAccount(String accountId) async {
    await _invoke({'op': 'logout_account', 'account_id': accountId});
  }

  @override
  Future<List<AccountSummary>> listAccounts() async {
    final data = await _invoke({'op': 'list_accounts'}) as List<dynamic>;
    return data.cast<Map<String, dynamic>>().map(_parseAccount).toList();
  }

  @override
  Future<List<ConversationSummary>> listConversations(String accountId) async {
    final data = await _invoke({
      'op': 'list_conversations',
      'account_id': accountId,
    }) as List<dynamic>;
    return data.cast<Map<String, dynamic>>().map(_parseConversation).toList();
  }

  @override
  Future<ConversationSummary> createConversation({
    required String accountId,
    required String peerId,
    required String title,
    required bool isGroup,
  }) async {
    final data = await _invoke({
      'op': 'create_conversation',
      'account_id': accountId,
      'peer_id': peerId,
      'title': title,
      'is_group': isGroup,
    }) as Map<String, dynamic>;
    return _parseConversation(data);
  }

  @override
  Future<List<MessageView>> listMessages(String accountId, String conversationId) async {
    final data = await _invoke({
      'op': 'list_messages',
      'account_id': accountId,
      'conversation_id': conversationId,
    }) as List<dynamic>;
    return data.cast<Map<String, dynamic>>().map(_parseMessage).toList();
  }

  @override
  Future<MessageView> sendText(String accountId, String conversationId, String text) async {
    final data = await _invoke({
      'op': 'send_text',
      'account_id': accountId,
      'conversation_id': conversationId,
      'text': text,
    }) as Map<String, dynamic>;
    return _parseMessage(data);
  }

  @override
  Future<int> syncMessages(String accountId) async {
    final data = await _invoke({
      'op': 'sync_messages',
      'account_id': accountId,
    }) as Map<String, dynamic>;
    return (data['new_messages'] as num?)?.toInt() ?? 0;
  }

  @override
  Future<void> updateConversationPolicy(
    String accountId,
    String conversationId,
    MultiSelectPolicyView policy, {
    required bool dualSignedApproved,
  }) async {
    await _invoke({
      'op': 'update_conversation_policy',
      'account_id': accountId,
      'conversation_id': conversationId,
      'policy': {
        'kem_algs': policy.kemAlgs,
        'sig_algs': policy.sigAlgs,
        'aead_algs': policy.aeadAlgs,
        'kdf_algs': policy.kdfAlgs,
      },
      'dual_signed_approved': dualSignedApproved,
    });
  }

  @override
  Future<RouteStatusView> getRouteStatus() async {
    final data = await _invoke({'op': 'get_route_status'}) as Map<String, dynamic>;
    return _parseRouteStatus(data);
  }

  @override
  Future<void> setTopologyPolicy(TopologyPolicyMode mode, {int maxHops = 4}) async {
    final data = await _invoke({
      'op': 'set_topology_policy',
      'mode': mode.name,
      'max_hops': maxHops,
    }) as Map<String, dynamic>;
    _routeStream.add(_parseRouteStatus(data));
  }

  @override
  Future<void> setPowerPolicy(PowerMeshPolicyTier tier) async {
    await _invoke({'op': 'set_power_policy', 'tier': tier.name});
  }

  @override
  Future<List<DeviceSummary>> listDevices(String accountId) async {
    final data = await _invoke({'op': 'list_devices', 'account_id': accountId}) as List<dynamic>;
    return data.cast<Map<String, dynamic>>().map(_parseDevice).toList();
  }

  @override
  Future<void> revokeDevice(String accountId, String deviceId) async {
    await _invoke({'op': 'revoke_device', 'account_id': accountId, 'device_id': deviceId});
  }

  @override
  Future<String> createQrPairingOffer(String accountId) async {
    final data = await _invoke({'op': 'create_qr_pairing_offer', 'account_id': accountId})
        as Map<String, dynamic>;
    return data['uri'] as String;
  }

  @override
  Future<Uint8List> readDecryptedChunk(String accountId, String chunkRef) async {
    final sendPort = await _ensureWorker();
    final replyPort = ReceivePort();
    try {
      sendPort.send(<Object?>['read_chunk', replyPort.sendPort, accountId, chunkRef]);
      final response = await replyPort.first as List<Object?>;
      final ok = response[0]! as bool;
      if (!ok) {
        throw StateError((response[1] as String?) ?? 'readDecryptedChunk worker error');
      }
      return response[1]! as Uint8List;
    } finally {
      replyPort.close();
    }
  }

  @override
  Future<void> validateThemeJson(String rawJson) async {
    await _invoke({'op': 'validate_theme_json', 'raw_json': rawJson});
  }

  @override
  Future<String> invokeWasmModAction(String modId, String actionId) async {
    final data = await _invoke({
      'op': 'invoke_wasm_mod_action',
      'mod_id': modId,
      'action_id': actionId,
    });
    return jsonEncode(data);
  }

  @override
  Stream<RouteStatusView> watchRouteStatus() => _routeStream.stream;

  void dispose() {
    _disposed = true;
    final fut = _workerPortFuture;
    if (fut != null) {
      unawaited(
        fut.then((port) => port.send(null)).catchError((_) {}),
      );
    }
    _workerIsolate?.kill(priority: Isolate.beforeNextEvent);
    _workerIsolate = null;
    unawaited(_routeStream.close());
  }
}
