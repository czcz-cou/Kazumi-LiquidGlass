import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:kazumi/services/logging/logger.dart';

/// Channel shared with `ios/Runner/NowPlayingBridge.swift`.
///
/// The native side owns iOS 27's NowPlaying framework. On older iOS versions
/// `AudioController` keeps using `audio_service` (MPNowPlayingInfoCenter).
class NowPlayingBridge {
  NowPlayingBridge({
    MethodChannel channel = const MethodChannel(
      'com.predidit.kazumi/now_playing',
    ),
    bool? isIos,
  })  : _channel = channel,
        _isIos = isIos ?? Platform.isIOS;

  final MethodChannel _channel;
  final bool _isIos;

  /// Whether the host OS is iOS. Non-iOS platforms never touch the channel.
  bool get isIos => _isIos;

  /// Asks the native bridge whether iOS 27's NowPlaying framework is usable.
  ///
  /// Returns false on older iOS versions, older builds without the bridge, or
  /// any platform error so callers fall back to the existing audio_service
  /// implementation.
  Future<bool> supportsMediaSession() async {
    if (!_isIos) {
      return false;
    }
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'getCapabilities',
      );
      return result?['mediaSession'] == true;
    } on MissingPluginException {
      return false;
    } catch (e) {
      KazumiLogger().w(
        'NowPlayingBridge: capability query failed',
        error: e,
      );
      return false;
    }
  }

  /// Registers the callback used for play/pause/seek/episode commands sent by
  /// the system's Now Playing UI.
  void setCommandHandler(
    Future<void> Function(NowPlayingCommand command)? handler,
  ) {
    if (!_isIos) {
      return;
    }
    if (handler == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'command') {
        return null;
      }
      final command = NowPlayingCommand.fromMethodCall(call);
      if (command == null) {
        KazumiLogger().w(
          'NowPlayingBridge: ignored malformed command ${call.arguments}',
        );
        return null;
      }
      try {
        await handler(command);
      } catch (e) {
        KazumiLogger().w(
          'NowPlayingBridge: command ${command.type.name} failed',
          error: e,
        );
      }
      return null;
    });
  }

  Future<void> update(NowPlayingSnapshot snapshot) async {
    if (!_isIos) {
      return;
    }
    try {
      await _channel.invokeMethod<void>('update', snapshot.toMap());
    } on MissingPluginException {
      // Older iOS builds without the bridge fall back to audio_service.
    } catch (e) {
      KazumiLogger().w('NowPlayingBridge: update failed', error: e);
    }
  }

  Future<void> clear() async {
    if (!_isIos) {
      return;
    }
    try {
      await _channel.invokeMethod<void>('clear');
    } on MissingPluginException {
      // Older iOS builds without the bridge fall back to audio_service.
    } catch (e) {
      KazumiLogger().w('NowPlayingBridge: clear failed', error: e);
    }
  }
}

/// Metadata and playback state pushed to the iOS Now Playing system UI.
class NowPlayingSnapshot {
  const NowPlayingSnapshot({
    required this.mediaId,
    required this.title,
    this.subtitle,
    this.album,
    this.artworkPath,
    this.duration,
    required this.position,
    required this.bufferedPosition,
    required this.playing,
    required this.loading,
    required this.buffering,
    required this.completed,
    required this.speed,
    required this.skipSeconds,
    required this.canSkipToNext,
    required this.canSkipToPrevious,
  });

  final String mediaId;
  final String title;
  final String? subtitle;
  final String? album;
  final String? artworkPath;
  final Duration? duration;
  final Duration position;
  final Duration bufferedPosition;
  final bool playing;
  final bool loading;
  final bool buffering;
  final bool completed;
  final double speed;
  final int skipSeconds;
  final bool canSkipToNext;
  final bool canSkipToPrevious;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'mediaId': mediaId,
      'title': title,
      'subtitle': subtitle,
      'album': album,
      'artworkPath': artworkPath,
      'durationMs': duration?.inMilliseconds ?? 0,
      'positionMs': position.inMilliseconds,
      'bufferedMs': bufferedPosition.inMilliseconds,
      'playing': playing,
      'loading': loading,
      'buffering': buffering,
      'completed': completed,
      'speed': speed,
      'skipSeconds': skipSeconds,
      'canSkipToNext': canSkipToNext,
      'canSkipToPrevious': canSkipToPrevious,
    };
  }
}

enum NowPlayingCommandType {
  play,
  pause,
  toggle,
  seek,
  skipForward,
  skipBackward,
  nextEpisode,
  previousEpisode,
}

/// A command coming back from iOS Now Playing.
class NowPlayingCommand {
  const NowPlayingCommand(
    this.type, {
    this.position,
    this.offset,
  });

  final NowPlayingCommandType type;

  /// Target position for [NowPlayingCommandType.seek].
  final Duration? position;

  /// Signed jump offset for skip forward/backward commands.
  final Duration? offset;

  static NowPlayingCommand? fromMethodCall(MethodCall call) {
    final arguments = call.arguments;
    if (arguments is! Map) {
      return null;
    }
    final action = arguments['action'];
    if (action is! String) {
      return null;
    }

    int? readInt(String key) {
      final value = arguments[key];
      if (value is int) {
        return value;
      }
      if (value is num) {
        return value.round();
      }
      if (value is String) {
        return int.tryParse(value);
      }
      return null;
    }

    switch (action) {
      case 'play':
        return const NowPlayingCommand(NowPlayingCommandType.play);
      case 'pause':
        return const NowPlayingCommand(NowPlayingCommandType.pause);
      case 'toggle':
        return const NowPlayingCommand(NowPlayingCommandType.toggle);
      case 'seek':
        final positionMs = readInt('positionMs');
        if (positionMs == null) {
          return null;
        }
        return NowPlayingCommand(
          NowPlayingCommandType.seek,
          position: Duration(milliseconds: positionMs < 0 ? 0 : positionMs),
        );
      case 'skipForward':
        final seconds = readInt('offsetSeconds');
        return NowPlayingCommand(
          NowPlayingCommandType.skipForward,
          offset: Duration(
            seconds: seconds == null || seconds <= 0 ? 15 : seconds,
          ),
        );
      case 'skipBackward':
        final seconds = readInt('offsetSeconds');
        final safeSeconds = seconds == null || seconds <= 0 ? 15 : seconds;
        return NowPlayingCommand(
          NowPlayingCommandType.skipBackward,
          offset: Duration(seconds: -safeSeconds),
        );
      case 'nextEpisode':
        return const NowPlayingCommand(NowPlayingCommandType.nextEpisode);
      case 'previousEpisode':
        return const NowPlayingCommand(NowPlayingCommandType.previousEpisode);
      default:
        return null;
    }
  }
}
