import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../application/echo_api.dart';

/// Custom [ImageProvider] that reads decrypted media chunks on-demand directly from
/// `libecho_storage` via [EchoApi.readDecryptedChunk] (`dart:ffi` raw bytes, never Base64).
@immutable
class EchoChunkImageProvider extends ImageProvider<EchoChunkImageProvider> {
  const EchoChunkImageProvider({
    required this.api,
    required this.accountId,
    required this.chunkRef,
    this.scale = 1.0,
  });

  final EchoApi api;
  final String accountId;
  final String chunkRef;
  final double scale;

  @override
  Future<EchoChunkImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<EchoChunkImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    EchoChunkImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: key.scale,
      debugLabel: 'EchoChunkImage($chunkRef)',
    );
  }

  Future<ui.Codec> _loadAsync(
    EchoChunkImageProvider key,
    ImageDecoderCallback decode,
  ) async {
    if (key.chunkRef.isEmpty ||
        key.chunkRef.contains('..') ||
        key.chunkRef.contains('://')) {
      throw StateError('Rejected unsafe chunk_ref: ${key.chunkRef}');
    }
    final bytes = await key.api.readDecryptedChunk(key.accountId, key.chunkRef);
    if (bytes.isEmpty) {
      throw StateError('Empty decrypted media chunk: ${key.chunkRef}');
    }
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return decode(buffer);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EchoChunkImageProvider &&
          other.accountId == accountId &&
          other.chunkRef == chunkRef &&
          other.scale == scale;

  @override
  int get hashCode => Object.hash(accountId, chunkRef, scale);
}
