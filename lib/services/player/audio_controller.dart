import 'dart:async';
import 'dart:io';
import 'package:audio_session/audio_session.dart';
import 'package:audio_service/audio_service.dart';
import 'package:audio_service_mpris/audio_service_mpris.dart';
import 'package:flutter/foundation.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/services/network/proxy_aware_image_cache_manager.dart';
import 'package:kazumi/services/player/now_playing_bridge.dart';
import 'package:kazumi/utils/async_session.dart';

typedef AudioCallback = Future<void> Function();
typedef AudioSeekCallback = Future<void> Function(Duration position);
typedef AudioSessionSetActiveOverride = Future<void> Function(bool active);
typedef ArtworkDownloadOverride = Future<File> Function(String url);

class AudioController {
  AudioController({
    NowPlayingBridge? nowPlayingBridge,
    @visibleForTesting AudioSessionSetActiveOverride? setActiveOverride,
    @visibleForTesting ArtworkDownloadOverride? artworkDownloadOverride,
  })  : _nowPlaying = nowPlayingBridge ?? NowPlayingBridge(),
        _setActiveOverride = setActiveOverride,
        _artworkDownloadOverride = artworkDownloadOverride;

  final NowPlayingBridge _nowPlaying;
  final AudioSessionSetActiveOverride? _setActiveOverride;
  final ArtworkDownloadOverride? _artworkDownloadOverride;
  _KazumiAudioHandler? _handler;
  Future<void>? _initFuture;
  String? _lastMediaItemCacheKey;
  AudioSession? _audioSession;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSubscription;
  StreamSubscription<void>? _becomingNoisySubscription;
  AudioCallback? _onPlay;
  AudioCallback? _onPause;
  AudioCallback? _onToggle;
  AudioCallback? _onSkipToNext;
  AudioCallback? _onSkipToPrevious;
  AudioSeekCallback? _onSeek;
  AudioSeekCallback? _onSeekBy;
  bool _playInterrupted = false;
  bool? _lastAudioSessionActive;
  final AsyncSessionOwner _sessions = AsyncSessionOwner();
  AsyncSession? _boundSession;
  bool _artworkPending = false;
  Uri? _artworkUri;
  bool _usingNativeNowPlaying = false;
  bool _sessionSuspended = false;
  bool _lastPlaying = false;
  Duration _lastPosition = Duration.zero;
  Duration? _lastDuration;

  Future<void> ensureInitialized() {
    _initFuture ??= _initialize();
    return _initFuture!;
  }

  Future<void> _initialize() async {
    if (Platform.isLinux) {
      AudioServiceMpris.init(
        dBusName: 'io.github.Predidit.Kazumi.channel.audio',
        identity: 'Kazumi Playback',
        canControl: true,
        canPlay: true,
        canPause: true,
        canGoNext: true,
        canGoPrevious: true,
      );
    }
    if (_nowPlaying.isIos) {
      _usingNativeNowPlaying = await _nowPlaying.supportsMediaSession();
    }
    if (_usingNativeNowPlaying) {
      // iOS 27+ is owned by the native NowPlaying bridge; keeping
      // audio_service out avoids two owners fighting over Now Playing.
      _nowPlaying.setCommandHandler(_handleNativeCommand);
    } else {
      late _KazumiAudioHandler rawHandler;
      await AudioService.init(
        builder: () {
          rawHandler = _KazumiAudioHandler();
          return rawHandler;
        },
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'io.github.Predidit.Kazumi.channel.audio',
          androidNotificationChannelName: 'Kazumi Playback',
          androidNotificationOngoing: true,
        ),
      );
      _handler = rawHandler;
    }
    // audio_session setup (including interruption and noisy listeners) is
    // independent of which Now Playing implementation is active.
    await _initializeAudioSession();
  }

  Future<void> _initializeAudioSession() async {
    try {
      _audioSession = await AudioSession.instance;
      await _audioSession!.configure(const AudioSessionConfiguration.music());

      _interruptionSubscription?.cancel();
      _interruptionSubscription = _audioSession!.interruptionEventStream.listen(
        _handleInterruptionEvent,
      );

      if (Platform.isAndroid || Platform.isIOS) {
        _becomingNoisySubscription?.cancel();
        _becomingNoisySubscription =
            _audioSession!.becomingNoisyEventStream.listen((_) {
          if (_isCurrentlyPlaying) {
            unawaited(_safePause());
          }
        });
      }
    } catch (e) {
      KazumiLogger().w('AudioController: audio_session init failed', error: e);
    }
  }

  bool get _isCurrentlyPlaying {
    if (_usingNativeNowPlaying) {
      return _lastPlaying;
    }
    return _handler?.playbackState.value.playing ?? _lastPlaying;
  }

  void _handleInterruptionEvent(AudioInterruptionEvent event) {
    final isPlaying = _isCurrentlyPlaying;
    if (event.begin) {
      if (!isPlaying) return;
      switch (event.type) {
        case AudioInterruptionType.pause:
        case AudioInterruptionType.unknown:
          _playInterrupted = true;
          unawaited(_safePause());
          break;
        case AudioInterruptionType.duck:
          break;
      }
      return;
    }

    if (event.type == AudioInterruptionType.pause && _playInterrupted) {
      _playInterrupted = false;
      unawaited(_safePlay());
      return;
    }
    _playInterrupted = false;
  }

  Future<void> _safePause() async {
    try {
      if (_onPause != null) {
        await _onPause!();
      }
      _lastPlaying = false;
    } catch (e) {
      KazumiLogger().w('AudioController: interruption pause failed', error: e);
    }
  }

  Future<void> _safePlay() async {
    try {
      if (_onPlay != null) {
        await _onPlay!();
      }
      _lastPlaying = true;
    } catch (e) {
      KazumiLogger().w('AudioController: interruption resume failed', error: e);
    }
  }

  Future<void> _setAudioSessionActive(bool active) async {
    if (_lastAudioSessionActive == active) return;
    final session = _audioSession;
    final override = _setActiveOverride;
    if (session == null && override == null) {
      _lastAudioSessionActive = null;
      return;
    }
    try {
      if (override != null) {
        await override(active);
      } else {
        await session!.setActive(active);
      }
      _lastAudioSessionActive = active;
    } catch (e) {
      _lastAudioSessionActive = null;
      KazumiLogger().w('AudioController: setActive($active) failed', error: e);
    }
  }

  Future<void> _handleNativeCommand(NowPlayingCommand command) async {
    switch (command.type) {
      case NowPlayingCommandType.play:
        _lastPlaying = true;
        await _onPlay?.call();
        return;
      case NowPlayingCommandType.pause:
        _lastPlaying = false;
        await _onPause?.call();
        return;
      case NowPlayingCommandType.toggle:
        final toggle = _onToggle;
        if (toggle != null) {
          await toggle();
        } else if (_lastPlaying) {
          _lastPlaying = false;
          await _onPause?.call();
        } else {
          _lastPlaying = true;
          await _onPlay?.call();
        }
        return;
      case NowPlayingCommandType.seek:
        await _onSeek?.call(command.position ?? Duration.zero);
        return;
      case NowPlayingCommandType.skipForward:
      case NowPlayingCommandType.skipBackward:
        final offset = command.offset ?? const Duration(seconds: 15);
        final onSeekBy = _onSeekBy;
        if (onSeekBy != null) {
          await onSeekBy(offset);
          return;
        }
        var target = _lastPosition + offset;
        if (target.isNegative) {
          target = Duration.zero;
        }
        final duration = _lastDuration;
        if (duration != null && duration > Duration.zero && target > duration) {
          target = duration;
        }
        await _onSeek?.call(target);
        return;
      case NowPlayingCommandType.nextEpisode:
        await _onSkipToNext?.call();
        return;
      case NowPlayingCommandType.previousEpisode:
        await _onSkipToPrevious?.call();
        return;
    }
  }

  Future<void> bindCallbacks({
    required AudioCallback onPlay,
    required AudioCallback onPause,
    required AudioCallback onSkipToNext,
    required AudioCallback onSkipToPrevious,
    required AudioSeekCallback onSeek,
    AudioCallback? onToggle,
    AudioSeekCallback? onSeekBy,
    required String? artworkUrl,
  }) async {
    final binding = _sessions.begin();
    _boundSession = null;
    _resetArtwork();
    _clearCallbacks();
    await ensureInitialized();
    if (binding.isStale) {
      return;
    }
    _onPlay = onPlay;
    _onPause = onPause;
    _onToggle = onToggle;
    _onSkipToNext = onSkipToNext;
    _onSkipToPrevious = onSkipToPrevious;
    _onSeek = onSeek;
    _onSeekBy = onSeekBy;
    _handler?.bindCallbacks(
      onPlay: onPlay,
      onPause: onPause,
      onSkipToNext: onSkipToNext,
      onSkipToPrevious: onSkipToPrevious,
      onSeek: onSeek,
    );
    _boundSession = binding;
    if (artworkUrl != null && artworkUrl.isNotEmpty) {
      _artworkPending = true;
      unawaited(_resolveArtwork(binding, artworkUrl));
    }
  }

  void _clearCallbacks() {
    _onPlay = null;
    _onPause = null;
    _onToggle = null;
    _onSkipToNext = null;
    _onSkipToPrevious = null;
    _onSeek = null;
    _onSeekBy = null;
    _handler?.clearCallbacks();
  }

  Future<void> updateSession({
    required String mediaId,
    required String title,
    String? album,
    String? artist,
    Duration? duration,
    required bool playing,
    required bool loading,
    required bool buffering,
    required bool completed,
    required Duration updatePosition,
    required Duration bufferedPosition,
    required double speed,
    int? queueIndex,
    required bool canSkipToNext,
    required bool canSkipToPrevious,
    int skipSeconds = 15,
  }) async {
    final binding = _boundSession;
    if (binding == null || binding.isStale) return;
    await ensureInitialized();
    if (binding.isStale) return;
    if (_sessionSuspended) return;
    _lastPlaying = playing;
    // iOS keeps the audio session active for the lifetime of the published
    // media session (including paused state) so Lock Screen / Dynamic Island
    // can resume it. Other platforms keep the original playing-based toggle.
    await _setAudioSessionActive(_nowPlaying.isIos ? true : playing);
    // Native Now Playing tolerates progressive artwork updates, so don't hold
    // metadata/playback hostage to a slow cover download. audio_service still
    // publishes MediaItem + PlaybackState together once artwork is resolved.
    if (binding.isStale || (!_usingNativeNowPlaying && _artworkPending)) return;

    final normalizedPosition = duration == null
        ? updatePosition
        : updatePosition > duration
            ? duration
            : updatePosition;
    final normalizedBufferedPosition = duration == null
        ? bufferedPosition
        : bufferedPosition > duration
            ? duration
            : bufferedPosition;
    _lastPosition = normalizedPosition;
    _lastDuration = duration;

    if (_usingNativeNowPlaying) {
      await _nowPlaying.update(
        NowPlayingSnapshot(
          mediaId: mediaId,
          title: title,
          subtitle: artist,
          album: album,
          artworkPath: _artworkUri?.toFilePath(),
          duration: duration,
          position: normalizedPosition,
          bufferedPosition: normalizedBufferedPosition,
          playing: playing,
          loading: loading,
          buffering: buffering,
          completed: completed,
          speed: speed,
          skipSeconds: skipSeconds,
          canSkipToNext: canSkipToNext,
          canSkipToPrevious: canSkipToPrevious,
        ),
      );
      return;
    }

    final handler = _handler;
    if (handler == null) return;

    final mediaItemCacheKey = [
      mediaId,
      title,
      album ?? '',
      artist ?? '',
      (duration ?? Duration.zero).inMilliseconds.toString(),
    ].join('|');

    if (_lastMediaItemCacheKey != mediaItemCacheKey) {
      _lastMediaItemCacheKey = mediaItemCacheKey;
      handler.publishMediaItem(
        MediaItem(
          id: mediaId,
          title: title,
          album: album,
          artist: artist,
          artUri: _artworkUri,
          duration: duration,
        ),
      );
    }

    final controls = <MediaControl>[
      if (canSkipToPrevious) MediaControl.skipToPrevious,
      if (playing) MediaControl.pause else MediaControl.play,
      if (canSkipToNext) MediaControl.skipToNext,
    ];

    final compactActionIndices = controls.isEmpty
        ? null
        : List<int>.generate(
            controls.length > 3 ? 3 : controls.length,
            (index) => index,
          );

    final processingState = completed
        ? AudioProcessingState.completed
        : loading
            ? AudioProcessingState.loading
            : buffering
                ? AudioProcessingState.buffering
                : AudioProcessingState.ready;

    handler.updatePlaybackState(
      PlaybackState(
        controls: controls,
        androidCompactActionIndices: compactActionIndices,
        systemActions: duration == null || duration == Duration.zero
            ? const {}
            : const {
                MediaAction.seek,
              },
        processingState: processingState,
        playing: playing,
        updatePosition: normalizedPosition,
        bufferedPosition: normalizedBufferedPosition,
        speed: speed,
        queueIndex: queueIndex,
      ),
    );
  }

  /// Clears the system Now Playing entry while keeping callbacks bound.
  ///
  /// Used on iOS when background playback is disabled (or playback finishes):
  /// the card should disappear rather than leave a misleading paused entry.
  /// Android/Linux/Windows keep their original behavior (no-op here).
  Future<void> suspendNowPlaying() async {
    if (!_nowPlaying.isIos) return;
    _sessionSuspended = true;
    await ensureInitialized();
    if (_usingNativeNowPlaying) {
      await _nowPlaying.clear();
    } else {
      _publishIdleToHandler();
      _lastMediaItemCacheKey = null;
    }
    _lastAudioSessionActive = null;
    await _setAudioSessionActive(false);
  }

  /// Allows [updateSession] to publish again after [suspendNowPlaying].
  Future<void> resumeNowPlaying() async {
    if (!_nowPlaying.isIos) return;
    _sessionSuspended = false;
    await ensureInitialized();
  }

  void _publishIdleToHandler() {
    final handler = _handler;
    if (handler == null) return;
    // The platform only stops on a transition into idle. Retain the current
    // controls so the intermediate state cannot repaint the notification.
    final current = handler.playbackState.value;
    if (current.processingState == AudioProcessingState.idle) {
      handler.updatePlaybackState(
        current.copyWith(
          processingState: AudioProcessingState.completed,
          playing: false,
        ),
      );
    }
    handler.updatePlaybackState(
      PlaybackState(
        controls: [],
        systemActions: const {},
        processingState: AudioProcessingState.idle,
        playing: false,
        updatePosition: Duration.zero,
        bufferedPosition: Duration.zero,
        speed: 1.0,
      ),
    );
  }

  void _resetArtwork() {
    _artworkPending = false;
    _artworkUri = null;
  }

  /// Resolves the session artwork to a local file.
  ///
  /// On audio_service paths the first publish waits for this, so each item
  /// reaches the platform in a single write: the plugin dispatches
  /// `setMediaItem` to a detached thread while `setState` runs inline, so it
  /// can land after [deactivate] and repost the notification that the idle
  /// state just cancelled. The native Now Playing path publishes immediately
  /// and picks up [_artworkUri] on a later update once this completes.
  Future<void> _resolveArtwork(AsyncSession binding, String artworkUrl) async {
    Uri? resolved;
    try {
      final override = _artworkDownloadOverride;
      final file = override != null
          ? await override(artworkUrl).timeout(const Duration(seconds: 8))
          : await ProxyAwareImageCacheManager.instance
              .getSingleFile(artworkUrl)
              .timeout(const Duration(seconds: 8));
      resolved = Uri.file(file.path);
    } catch (e) {
      KazumiLogger().w('AudioController: artwork resolution failed', error: e);
    }
    if (binding.isStale) return;
    _artworkUri = resolved;
    _artworkPending = false;
  }

  Future<void> deactivate() {
    final deactivation = _sessions.begin();
    _boundSession = null;
    _resetArtwork();
    _clearCallbacks();
    _playInterrupted = false;
    _lastPlaying = false;
    _lastPosition = Duration.zero;
    _lastDuration = null;
    _sessionSuspended = false;
    final initialization = _initFuture;
    if (initialization == null) {
      return Future<void>.value();
    }
    return _deactivate(deactivation, initialization);
  }

  Future<void> _deactivate(
    AsyncSession deactivation,
    Future<void> initialization,
  ) async {
    await initialization;
    if (deactivation.isStale) return;
    _lastMediaItemCacheKey = null;
    _lastAudioSessionActive = null;
    if (_usingNativeNowPlaying) {
      await _nowPlaying.clear();
      if (deactivation.isStale) return;
      await _setAudioSessionActive(false);
      return;
    }
    await _setAudioSessionActive(false);
    if (deactivation.isStale) return;
    _publishIdleToHandler();
  }
}

class _KazumiAudioHandler extends BaseAudioHandler with SeekHandler {
  AudioCallback? _onPlay;
  AudioCallback? _onPause;
  AudioCallback? _onSkipToNext;
  AudioCallback? _onSkipToPrevious;
  AudioSeekCallback? _onSeek;

  void bindCallbacks({
    required AudioCallback onPlay,
    required AudioCallback onPause,
    required AudioCallback onSkipToNext,
    required AudioCallback onSkipToPrevious,
    required AudioSeekCallback onSeek,
  }) {
    _onPlay = onPlay;
    _onPause = onPause;
    _onSkipToNext = onSkipToNext;
    _onSkipToPrevious = onSkipToPrevious;
    _onSeek = onSeek;
  }

  void clearCallbacks() {
    _onPlay = null;
    _onPause = null;
    _onSkipToNext = null;
    _onSkipToPrevious = null;
    _onSeek = null;
  }

  void publishMediaItem(MediaItem item) {
    mediaItem.add(item);
  }

  void updatePlaybackState(PlaybackState state) {
    playbackState.add(state);
  }

  @override
  Future<void> play() async {
    if (_onPlay != null) {
      await _onPlay!();
    }
  }

  @override
  Future<void> pause() async {
    if (_onPause != null) {
      await _onPause!();
    }
  }

  @override
  Future<void> seek(Duration position) async {
    if (_onSeek != null) {
      await _onSeek!(position);
    }
  }

  @override
  Future<void> skipToNext() async {
    if (_onSkipToNext != null) {
      await _onSkipToNext!();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_onSkipToPrevious != null) {
      await _onSkipToPrevious!();
    }
  }
}
