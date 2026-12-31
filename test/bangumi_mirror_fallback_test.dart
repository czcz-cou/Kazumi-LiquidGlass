import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:kazumi/request/clients/bangumi_client.dart';
import 'package:kazumi/request/core/dio_factory.dart';
import 'package:kazumi/request/core/network_exception.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:logger/logger.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

const _searchUrl = 'https://api.bgm.tv/v0/search/subjects?limit=20&offset=0';

Map<String, dynamic> _searchBody() => <String, dynamic>{
  'keyword': '大主宰',
  'sort': 'heat',
  'filter': <String, dynamic>{
    'type': [2],
    'tag': <String>[],
    'rank': ['>=0', '<=99999'],
    'nsfw': false,
  },
};

void main() {
  late Directory directory;
  late PathProviderPlatform originalPathProvider;
  late _RecordingAdapter adapter;

  setUpAll(() async {
    Logger.level = Level.off;
    directory = await Directory.systemTemp.createTemp(
      'kazumi_mirror_fallback_test_',
    );
    originalPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _TestPaths(directory.path);
    Hive.init(directory.path);
    await GStorage.init();
  });

  setUp(() async {
    await GStorage.putSetting(SettingsKeys.bangumiAcceleration, 'mirror');
    BangumiClient.debugHasMirrorCredentials = null;
    DioFactory.reset();
    adapter = _RecordingAdapter();
    DioFactory.bangumiDio.httpClientAdapter.close();
    DioFactory.bangumiDio.httpClientAdapter = adapter;
  });

  tearDownAll(() async {
    BangumiClient.debugHasMirrorCredentials = null;
    DioFactory.bangumiDio.close(force: true);
    DioFactory.reset();
    await Hive.close();
    PathProviderPlatform.instance = originalPathProvider;
    final testRoot = directory.absolute.path;
    expect(testRoot.startsWith(Directory.systemTemp.absolute.path), isTrue);
    expect(
      directory.uri.pathSegments.where((part) => part.isNotEmpty).last,
      startsWith('kazumi_mirror_fallback_test_'),
    );
    await directory.delete(recursive: true);
  });

  test(
    'mirror search without build credentials uses official API over ECH',
    () async {
      await BangumiClient.instance.post(_searchUrl, data: _searchBody());

      final request = adapter.requests.single;
      expect(request.uri.host, 'api.bgm.tv');
      expect(request.uri.path, '/v0/search/subjects');
      expect(request.uri.queryParameters['limit'], '20');
      expect(request.uri.queryParameters['offset'], '0');
      expect(request.extra['ech'], isTrue);
      expect(request.headers.containsKey('X-AppId'), isFalse);
      expect(request.headers.containsKey('X-Signature'), isFalse);
    },
  );

  test(
    'mirror search with credentials keeps mirror URL and signs request',
    () async {
      BangumiClient.debugHasMirrorCredentials = true;
      await BangumiClient.instance.post(_searchUrl, data: _searchBody());

      final request = adapter.requests.single;
      expect(request.uri.host, 'api.kazumi.fyi');
      expect(request.uri.path, '/v0/search/subjects');
      expect(request.uri.query, 'limit=20&offset=0');
      expect(request.headers['X-AppId'], isNotNull);
      expect(request.headers['X-Timestamp'], isA<int>());
      expect(request.headers['X-Signature'], isA<String>());
      expect(request.extra['ech'], isNull);
    },
  );

  test('mirror signature rejection retries once over ECH', () async {
    BangumiClient.debugHasMirrorCredentials = true;
    adapter.respond = (request) async {
      if (request.uri.host == 'api.kazumi.fyi') {
        return _json({
          'error': {
            'code': 'unauthorized',
            'message': 'invalid request signature',
          },
        }, status: 401);
      }
      return _json({'data': <dynamic>[]});
    };

    final data = await BangumiClient.instance.post(
      _searchUrl,
      data: _searchBody(),
    );

    expect(data, {'data': <dynamic>[]});
    expect(adapter.requests, hasLength(2));
    expect(adapter.requests.first.uri.host, 'api.kazumi.fyi');
    expect(adapter.requests.last.uri.host, 'api.bgm.tv');
    expect(adapter.requests.last.extra['ech'], isTrue);
    expect(adapter.requests.last.headers.containsKey('X-Signature'), isFalse);
  });

  test('comment paths also fall back to ECH without credentials', () async {
    await BangumiClient.instance.get(
      'https://next.bgm.tv/p1/subjects/1/comments?limit=20&offset=0',
    );

    final request = adapter.requests.single;
    expect(request.uri.host, 'next.bgm.tv');
    expect(request.uri.path, '/p1/subjects/1/comments');
    expect(request.extra['ech'], isTrue);
  });

  test(
    'unsigned mirror paths stay on the mirror without credentials',
    () async {
      await BangumiClient.instance.get('https://next.bgm.tv/p1/calendar');

      final request = adapter.requests.single;
      expect(request.uri.host, 'api.kazumi.fyi');
      expect(request.uri.path, '/p1/calendar');
      expect(request.extra['ech'], isNull);
    },
  );

  test('non-signature mirror errors are surfaced without retrying', () async {
    BangumiClient.debugHasMirrorCredentials = true;
    adapter.respond = (_) async => _json({'error': 'boom'}, status: 502);

    await expectLater(
      BangumiClient.instance.post(_searchUrl, data: _searchBody()),
      throwsA(isA<NetworkException>()),
    );
    expect(adapter.requests, hasLength(1));
    expect(adapter.requests.single.uri.host, 'api.kazumi.fyi');
  });
}

ResponseBody _json(Object data, {int status = 200}) => ResponseBody.fromString(
  jsonEncode(data),
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

class _RecordingAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  Future<ResponseBody> Function(RequestOptions) respond = (_) async =>
      _json({'data': <dynamic>[]});

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

class _TestPaths extends PathProviderPlatform {
  _TestPaths(this.path);
  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}
