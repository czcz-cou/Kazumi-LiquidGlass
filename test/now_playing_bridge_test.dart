import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/services/player/audio_controller.dart';
import 'package:kazumi/services/player/now_playing_bridge.dart';

class _FakeNowPlayingBridge extends NowPlayingBridge {
  _FakeNowPlayingBridge() : super(isIos: true);

  bool supports = true;
  Future<void> Function(NowPlayingCommand command)? handler;
  final List<NowPlayingSnapshot> updates = <NowPlayingSnapshot>[];
  int clearCount = 0;

  @override
  Future<bool> supportsMediaSession() async => supports;

  @override
  void setCommandHandler(
    Future<void> Function(NowPlayingCommand command)? handler,
  ) {
    this.handler = handler;
  }

  @override
  Future<void> update(NowPlayingSnapshot snapshot) async {
    updates.add(snapshot);
  }

  @override
  Future<void> clear() async {
    clearCount++;
  }
}

NowPlayingSnapshot _snapshot({
  String mediaId = '1_0_1',
  String title = '番名',
  String subtitle = '第 1 集 · 第一话',
  Duration duration = const Duration(minutes: 24),
  Duration position = const Duration(minutes: 5),
  bool playing = true,
  bool completed = false,
  bool canSkipToNext = true,
  bool canSkipToPrevious = false,
  int skipSeconds = 15,
}) {
  return NowPlayingSnapshot(
    mediaId: mediaId,
    title: title,
    subtitle: subtitle,
    album: 'plugin',
    artworkPath: '/tmp/cover.jpg',
    duration: duration,
    position: position,
    bufferedPosition: const Duration(minutes: 8),
    playing: playing,
    loading: false,
    buffering: false,
    completed: completed,
    speed: 1.5,
    skipSeconds: skipSeconds,
    canSkipToNext: canSkipToNext,
    canSkipToPrevious: canSkipToPrevious,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final channel = MethodChannel('test/now_playing_bridge');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  group('NowPlayingSnapshot', () {
    test('serializes the payload expected by NowPlayingBridge.swift', () {
      final map = _snapshot(position: const Duration(milliseconds: 1234))
          .toMap();
      expect(map['mediaId'], '1_0_1');
      expect(map['title'], '番名');
      expect(map['subtitle'], '第 1 集 · 第一话');
      expect(map['album'], 'plugin');
      expect(map['artworkPath'], '/tmp/cover.jpg');
      expect(map['durationMs'], 24 * 60 * 1000);
      expect(map['positionMs'], 1234);
      expect(map['bufferedMs'], 8 * 60 * 1000);
      expect(map['playing'], isTrue);
      expect(map['loading'], isFalse);
      expect(map['buffering'], isFalse);
      expect(map['completed'], isFalse);
      expect(map['speed'], 1.5);
      expect(map['skipSeconds'], 15);
      expect(map['canSkipToNext'], isTrue);
      expect(map['canSkipToPrevious'], isFalse);
    });
  });

  group('NowPlayingCommand', () {
    test('parses every remote command sent by the native bridge', () {
      final play = NowPlayingCommand.fromMethodCall(
        const MethodCall('command', {'action': 'play'}),
      );
      expect(play?.type, NowPlayingCommandType.play);

      final pause = NowPlayingCommand.fromMethodCall(
        const MethodCall('command', {'action': 'pause'}),
      );
      expect(pause?.type, NowPlayingCommandType.pause);

      final toggle = NowPlayingCommand.fromMethodCall(
        const MethodCall('command', {'action': 'toggle'}),
      );
      expect(toggle?.type, NowPlayingCommandType.toggle);

      final seek = NowPlayingCommand.fromMethodCall(
        const MethodCall('command', {'action': 'seek', 'positionMs': 42000}),
      );
      expect(seek?.type, NowPlayingCommandType.seek);
      expect(seek?.position, const Duration(seconds: 42));

      final forward = NowPlayingCommand.fromMethodCall(
        const MethodCall(
          'command',
          {'action': 'skipForward', 'offsetSeconds': 10},
        ),
      );
      expect(forward?.type, NowPlayingCommandType.skipForward);
      expect(forward?.offset, const Duration(seconds: 10));

      final backward = NowPlayingCommand.fromMethodCall(
        const MethodCall(
          'command',
          {'action': 'skipBackward', 'offsetSeconds': 10},
        ),
      );
      expect(backward?.type, NowPlayingCommandType.skipBackward);
      expect(backward?.offset, const Duration(seconds: -10));

      final next = NowPlayingCommand.fromMethodCall(
        const MethodCall('command', {'action': 'nextEpisode'}),
      );
      expect(next?.type, NowPlayingCommandType.nextEpisode);

      final previous = NowPlayingCommand.fromMethodCall(
        const MethodCall('command', {'action': 'previousEpisode'}),
      );
      expect(previous?.type, NowPlayingCommandType.previousEpisode);
    });

    test('defaults skip offsets and rejects malformed commands', () {
      final forward = NowPlayingCommand.fromMethodCall(
        const MethodCall('command', {'action': 'skipForward'}),
      );
      expect(forward?.offset, const Duration(seconds: 15));

      final backward = NowPlayingCommand.fromMethodCall(
        const MethodCall(
          'command',
          {'action': 'skipBackward', 'offsetSeconds': -5},
        ),
      );
      expect(backward?.offset, const Duration(seconds: -15));

      expect(
        NowPlayingCommand.fromMethodCall(
          const MethodCall('command', {'action': 'seek'}),
        ),
        isNull,
      );
      expect(
        NowPlayingCommand.fromMethodCall(
          const MethodCall('command', {'action': 'unknown'}),
        ),
        isNull,
      );
      expect(
        NowPlayingCommand.fromMethodCall(
          const MethodCall('command', 'not-a-map'),
        ),
        isNull,
      );
    });
  });

  group('NowPlayingBridge channel', () {
    test('queries capabilities and maps the mediaSession flag', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return <String, dynamic>{'mediaSession': true};
      });
      final bridge = NowPlayingBridge(channel: channel, isIos: true);
      expect(await bridge.supportsMediaSession(), isTrue);
      expect(calls.single.method, 'getCapabilities');

      messenger.setMockMethodCallHandler(channel, (call) async {
        return <String, dynamic>{'mediaSession': false};
      });
      expect(await bridge.supportsMediaSession(), isFalse);
    });

    test('falls back to false when the native bridge is unavailable',
        () async {
      messenger.setMockMethodCallHandler(channel, null);
      final bridge = NowPlayingBridge(channel: channel, isIos: true);
      expect(await bridge.supportsMediaSession(), isFalse);
    });

    test('is inert on non-iOS platforms', () async {
      var called = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        called = true;
        return null;
      });
      final bridge = NowPlayingBridge(channel: channel, isIos: false);
      expect(await bridge.supportsMediaSession(), isFalse);
      await bridge.update(_snapshot());
      await bridge.clear();
      expect(called, isFalse);
    });

    test('forwards update and clear over the channel', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return null;
      });
      final bridge = NowPlayingBridge(channel: channel, isIos: true);
      await bridge.update(_snapshot());
      await bridge.clear();

      expect(calls.map((call) => call.method), ['update', 'clear']);
      final arguments = calls.first.arguments as Map;
      expect(arguments['title'], '番名');
      expect(arguments['playing'], isTrue);
    });

    test('delivers native command callbacks and ignores bad payloads',
        () async {
      final received = <NowPlayingCommand>[];
      final bridge = NowPlayingBridge(channel: channel, isIos: true);
      bridge.setCommandHandler((command) async {
        received.add(command);
      });

      const codec = StandardMethodCodec();
      Future<void> incoming(Object? arguments) {
        return messenger.handlePlatformMessage(
          channel.name,
          codec.encodeMethodCall(MethodCall('command', arguments)),
          (_) {},
        );
      }

      await incoming({'action': 'pause'});
      await incoming({'action': 'seek', 'positionMs': 9000});
      await incoming({'action': 'bad'});
      await incoming({'action': 'skipBackward', 'offsetSeconds': 5});

      expect(received.map((command) => command.type), [
        NowPlayingCommandType.pause,
        NowPlayingCommandType.seek,
        NowPlayingCommandType.skipBackward,
      ]);
      expect(received[1].position, const Duration(seconds: 9));
      expect(received[2].offset, const Duration(seconds: -5));

      bridge.setCommandHandler(null);
    });
  });

  group('AudioController native Now Playing path', () {
    test('publishes snapshots, handles remote commands and clears', () async {
      final bridge = _FakeNowPlayingBridge();
      final controller = AudioController(nowPlayingBridge: bridge);
      var playCalls = 0;
      var pauseCalls = 0;
      var toggleCalls = 0;
      final seeks = <Duration>[];
      var nextCalls = 0;
      var previousCalls = 0;

      await controller.bindCallbacks(
        onPlay: () async {
          playCalls++;
        },
        onPause: () async {
          pauseCalls++;
        },
        onToggle: () async {
          toggleCalls++;
        },
        onSkipToNext: () async {
          nextCalls++;
        },
        onSkipToPrevious: () async {
          previousCalls++;
        },
        onSeek: (position) async {
          seeks.add(position);
        },
        onSeekBy: (offset) async {
          seeks.add(offset);
        },
        artworkUrl: null,
      );

      expect(bridge.handler, isNotNull);
      expect(bridge.updates, isEmpty);

      await controller.updateSession(
        mediaId: '1_0_1',
        title: '番名',
        album: 'plugin',
        artist: '第 1 集 · 第一话',
        duration: const Duration(minutes: 24),
        playing: true,
        loading: false,
        buffering: false,
        completed: false,
        updatePosition: const Duration(minutes: 30),
        bufferedPosition: const Duration(minutes: 30),
        speed: 1.0,
        queueIndex: 0,
        canSkipToNext: true,
        canSkipToPrevious: false,
        skipSeconds: 10,
      );

      final snapshot = bridge.updates.single;
      expect(snapshot.mediaId, '1_0_1');
      expect(snapshot.title, '番名');
      expect(snapshot.subtitle, '第 1 集 · 第一话');
      expect(snapshot.playing, isTrue);
      expect(snapshot.position, const Duration(minutes: 24));
      expect(snapshot.bufferedPosition, const Duration(minutes: 24));
      expect(snapshot.skipSeconds, 10);
      expect(snapshot.canSkipToNext, isTrue);
      expect(snapshot.canSkipToPrevious, isFalse);

      await bridge.handler!(
        const NowPlayingCommand(NowPlayingCommandType.play),
      );
      await bridge.handler!(
        const NowPlayingCommand(NowPlayingCommandType.pause),
      );
      await bridge.handler!(
        const NowPlayingCommand(NowPlayingCommandType.toggle),
      );
      await bridge.handler!(
        const NowPlayingCommand(
          NowPlayingCommandType.seek,
          position: Duration(seconds: 12),
        ),
      );
      await bridge.handler!(
        const NowPlayingCommand(
          NowPlayingCommandType.skipForward,
          offset: Duration(seconds: 10),
        ),
      );
      await bridge.handler!(
        const NowPlayingCommand(NowPlayingCommandType.nextEpisode),
      );
      await bridge.handler!(
        const NowPlayingCommand(NowPlayingCommandType.previousEpisode),
      );

      expect(playCalls, 1);
      expect(pauseCalls, 1);
      expect(toggleCalls, 1);
      expect(nextCalls, 1);
      expect(previousCalls, 1);
      expect(seeks, [
        const Duration(seconds: 12),
        const Duration(seconds: 10),
      ]);

      // Suspended sessions (background playback off / completion) drop
      // updates until resumed, so the system entry stays dismissed.
      await controller.suspendNowPlaying();
      expect(bridge.clearCount, 1);
      await controller.updateSession(
        mediaId: '1_0_2',
        title: '番名',
        artist: '第 2 集',
        duration: const Duration(minutes: 24),
        playing: true,
        loading: false,
        buffering: false,
        completed: false,
        updatePosition: Duration.zero,
        bufferedPosition: Duration.zero,
        speed: 1.0,
        canSkipToNext: true,
        canSkipToPrevious: true,
      );
      expect(bridge.updates, hasLength(1));

      await controller.resumeNowPlaying();
      await controller.updateSession(
        mediaId: '1_0_2',
        title: '番名',
        artist: '第 2 集',
        duration: const Duration(minutes: 24),
        playing: true,
        loading: false,
        buffering: false,
        completed: false,
        updatePosition: Duration.zero,
        bufferedPosition: Duration.zero,
        speed: 1.0,
        canSkipToNext: true,
        canSkipToPrevious: true,
      );
      expect(bridge.updates, hasLength(2));
      expect(bridge.updates.last.mediaId, '1_0_2');

      await controller.deactivate();
      expect(bridge.clearCount, 2);
    });

    test('ignores updates after deactivate and on native command fallbacks',
        () async {
      final bridge = _FakeNowPlayingBridge();
      final controller = AudioController(nowPlayingBridge: bridge);
      final seeks = <Duration>[];
      var pauseCalls = 0;
      var playCalls = 0;

      await controller.bindCallbacks(
        onPlay: () async {
          playCalls++;
        },
        onPause: () async {
          pauseCalls++;
        },
        onSkipToNext: () async {},
        onSkipToPrevious: () async {},
        onSeek: (position) async {
          seeks.add(position);
        },
        artworkUrl: null,
      );
      await controller.updateSession(
        mediaId: '1_0_1',
        title: '番名',
        artist: '第 1 集',
        duration: const Duration(minutes: 24),
        playing: true,
        loading: false,
        buffering: false,
        completed: false,
        updatePosition: const Duration(seconds: 20),
        bufferedPosition: const Duration(seconds: 20),
        speed: 1.0,
        canSkipToNext: false,
        canSkipToPrevious: false,
      );
      final handler = bridge.handler!;

      await handler(
        const NowPlayingCommand(
          NowPlayingCommandType.skipBackward,
          offset: Duration(seconds: -30),
        ),
      );
      expect(seeks.single, Duration.zero);

      await handler(
        const NowPlayingCommand(
          NowPlayingCommandType.skipForward,
          offset: Duration(seconds: 30),
        ),
      );
      expect(seeks.last, const Duration(seconds: 50));

      // toggle falls back to pause/play when onToggle is not supplied.
      await handler(const NowPlayingCommand(NowPlayingCommandType.toggle));
      expect(pauseCalls, 1);
      await handler(const NowPlayingCommand(NowPlayingCommandType.toggle));
      expect(playCalls, 1);

      await controller.deactivate();
      final updatesBefore = bridge.updates.length;
      await controller.updateSession(
        mediaId: '1_0_1',
        title: '番名',
        artist: '第 1 集',
        duration: const Duration(minutes: 24),
        playing: true,
        loading: false,
        buffering: false,
        completed: false,
        updatePosition: Duration.zero,
        bufferedPosition: Duration.zero,
        speed: 1.0,
        canSkipToNext: false,
        canSkipToPrevious: false,
      );
      expect(bridge.updates.length, updatesBefore);
    });

    test('native path publishes while artwork is still pending (P2-1)',
        () async {
      final bridge = _FakeNowPlayingBridge();
      final completer = Completer<File>();
      addTearDown(() {
        if (!completer.isCompleted) {
          completer.complete(
              File('${Directory.systemTemp.path}/fallback.jpg'));
        }
      });
      final controller = AudioController(
        nowPlayingBridge: bridge,
        artworkDownloadOverride: (url) {
          expect(url, 'https://example.com/cover.jpg');
          return completer.future;
        },
      );

      await controller.bindCallbacks(
        onPlay: () async {},
        onPause: () async {},
        onSkipToNext: () async {},
        onSkipToPrevious: () async {},
        onSeek: (position) async {},
        artworkUrl: 'https://example.com/cover.jpg',
      );

      Future<void> push(Duration position) {
        return controller.updateSession(
          mediaId: '1_0_1',
          title: '番名',
          artist: '第 1 集',
          duration: const Duration(minutes: 24),
          playing: true,
          loading: false,
          buffering: false,
          completed: false,
          updatePosition: position,
          bufferedPosition: position,
          speed: 1.0,
          canSkipToNext: true,
          canSkipToPrevious: false,
        );
      }

      await push(const Duration(seconds: 20));
      expect(bridge.updates, hasLength(1));
      expect(bridge.updates.single.artworkPath, isNull);
      expect(bridge.updates.single.title, '番名');
      expect(bridge.updates.single.position, const Duration(seconds: 20));

      final coverFile =
          File('${Directory.systemTemp.path}/kazumi-cover-ready.jpg');
      completer.complete(coverFile);
      await pumpEventQueue();
      await push(const Duration(seconds: 21));
      expect(bridge.updates, hasLength(2));
      final expectedPath = Uri.file(coverFile.path).toFilePath();
      expect(bridge.updates.last.artworkPath, expectedPath);

      await controller.deactivate();
    });

    test('failed setActive is not cached and retries next update (P2-5)',
        () async {
      final bridge = _FakeNowPlayingBridge();
      final calls = <bool>[];
      var failNext = true;
      final controller = AudioController(
        nowPlayingBridge: bridge,
        setActiveOverride: (active) async {
          calls.add(active);
          if (failNext) {
            failNext = false;
            throw StateError('simulated setActive failure');
          }
        },
      );

      await controller.bindCallbacks(
        onPlay: () async {},
        onPause: () async {},
        onSkipToNext: () async {},
        onSkipToPrevious: () async {},
        onSeek: (position) async {},
        artworkUrl: null,
      );

      Future<void> push() {
        return controller.updateSession(
          mediaId: '1_0_1',
          title: '番名',
          artist: '第 1 集',
          duration: const Duration(minutes: 24),
          playing: true,
          loading: false,
          buffering: false,
          completed: false,
          updatePosition: Duration.zero,
          bufferedPosition: Duration.zero,
          speed: 1.0,
          canSkipToNext: false,
          canSkipToPrevious: false,
        );
      }

      await push();
      expect(calls, [true]);
      expect(bridge.updates, hasLength(1));

      // The failed activation must be retried rather than skipped by cache.
      await push();
      expect(calls, [true, true]);
      expect(bridge.updates, hasLength(2));

      // Once succeeded, the cache suppresses redundant calls again.
      await push();
      expect(calls, [true, true]);
      expect(bridge.updates, hasLength(3));

      await controller.deactivate();
      expect(calls.last, false);
    });
  });
}
