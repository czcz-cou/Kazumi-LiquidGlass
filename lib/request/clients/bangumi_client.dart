import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:kazumi/request/config/api_endpoints.dart';
import 'package:kazumi/request/core/dio_factory.dart';
import 'package:kazumi/request/core/ech_adapter.dart';
import 'package:kazumi/request/core/network_error_mapper.dart';
import 'package:kazumi/services/network/bangumi_acceleration.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/utils/bangumi_mirror_credentials.dart';
import 'package:kazumi/utils/constants.dart';
import 'package:kazumi/utils/crypto.dart';

class BangumiClient {
  BangumiClient._();

  static final BangumiClient instance = BangumiClient._();

  /// Overrides whether the build injected the mirror signing credentials.
  /// Tests set this; null falls back to the dart-define values.
  @visibleForTesting
  static bool? debugHasMirrorCredentials;

  Future<dynamic> get(
    String url, {
    Map<String, dynamic>? queryParameters,
    bool requiresAuth = false,
    String? accessToken,
    CancelToken? cancelToken,
  }) => _request(
    'GET',
    url,
    queryParameters: queryParameters,
    requiresAuth: requiresAuth,
    accessToken: accessToken,
    cancelToken: cancelToken,
  );

  Future<dynamic> post(
    String url, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    bool requiresAuth = false,
    CancelToken? cancelToken,
  }) => _request(
    'POST',
    url,
    data: data,
    queryParameters: queryParameters,
    requiresAuth: requiresAuth,
    cancelToken: cancelToken,
  );

  Future<dynamic> _request(
    String method,
    String url, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    required bool requiresAuth,
    String? accessToken,
    CancelToken? cancelToken,
  }) async {
    final uri = Uri.parse(url);
    final route = _route(uri, requiresAuth);
    final signedMirrorCall = _isProtectedMirrorPath(method, uri.path);
    // The mirror only serves signed search/comment paths. Builds without
    // injected KAZUMI credentials cannot sign them, so call the official API
    // over ECH instead of failing every request with HTTP 401.
    final resolvedRoute =
        route == BangumiAcceleration.mirror &&
            signedMirrorCall &&
            !_hasMirrorCredentials
        ? BangumiAcceleration.ech
        : route;
    try {
      final response = await _send(
        method: method,
        url: url,
        uri: uri,
        data: data,
        queryParameters: queryParameters,
        route: resolvedRoute,
        requiresAuth: requiresAuth,
        accessToken: accessToken,
        cancelToken: cancelToken,
      );
      return response.data;
    } on DioException catch (e) {
      if (resolvedRoute != BangumiAcceleration.mirror ||
          !signedMirrorCall ||
          !_isMirrorSignatureRejection(e)) {
        throw await NetworkErrorMapper.mapException(e);
      }
      // Stale or revoked credentials must not take search and comments down.
      try {
        final response = await _send(
          method: method,
          url: url,
          uri: uri,
          data: data,
          queryParameters: queryParameters,
          route: BangumiAcceleration.ech,
          requiresAuth: requiresAuth,
          accessToken: accessToken,
          cancelToken: cancelToken,
        );
        return response.data;
      } on DioException catch (retryError) {
        throw await NetworkErrorMapper.mapException(retryError);
      }
    }
  }

  Future<Response<dynamic>> _send({
    required String method,
    required String url,
    required Uri uri,
    Object? data,
    Map<String, dynamic>? queryParameters,
    required BangumiAcceleration route,
    required bool requiresAuth,
    String? accessToken,
    CancelToken? cancelToken,
  }) {
    final mirrorUrl =
        ApiEndpoints.bangumiMirrorDomain +
        uri.path +
        (uri.hasQuery ? '?${uri.query}' : '');
    return DioFactory.bangumiDio.request(
      route == BangumiAcceleration.mirror ? mirrorUrl : url,
      data: data,
      queryParameters: queryParameters,
      options: Options(
        method: method,
        headers: _headers(
          route: route,
          requiresAuth: requiresAuth,
          accessToken: accessToken,
          method: method,
          path: uri.path,
          data: data,
        ),
        extra: route == BangumiAcceleration.ech ? echExtra : null,
      ),
      cancelToken: cancelToken,
    );
  }

  bool _isMirrorSignatureRejection(DioException e) =>
      e.type == DioExceptionType.badResponse &&
      (e.response?.statusCode == 401 || e.response?.statusCode == 403);

  bool get _hasMirrorCredentials =>
      debugHasMirrorCredentials ??
      ((bangumiMirrorCredentials['id'] ?? '').isNotEmpty &&
          (bangumiMirrorCredentials['value'] ?? '').isNotEmpty);

  /// Requests carrying the access token only reach the official API over ECH.
  BangumiAcceleration _route(Uri uri, bool requiresAuth) {
    if (!ApiEndpoints.bangumiPublicApiHosts.contains(uri.host)) {
      return BangumiAcceleration.direct;
    }
    return requiresAuth ? BangumiAcceleration.ech : BangumiAcceleration.current;
  }

  Map<String, dynamic> _headers({
    required BangumiAcceleration route,
    required bool requiresAuth,
    String? accessToken,
    required String method,
    required String path,
    Object? data,
  }) {
    final headers = <String, dynamic>{...bangumiHTTPHeader};
    final token =
        (accessToken ??
                GStorage.getSetting<String>(SettingsKeys.bangumiAccessToken))
            .trim();
    if (requiresAuth && route == BangumiAcceleration.ech && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    if (route == BangumiAcceleration.mirror &&
        _isProtectedMirrorPath(method, path)) {
      final timestamp = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final body = data == null ? '' : jsonEncode(data);
      headers['X-AppId'] = bangumiMirrorCredentials['id'];
      headers['X-Timestamp'] = timestamp;
      headers['X-Signature'] = generateBangumiMirrorSearchSignature(
        method: method,
        path: path,
        body: body,
        timestamp: timestamp,
      );
    }
    return headers;
  }

  bool _isProtectedMirrorPath(String method, String path) {
    if (method == 'POST' && path == '/v0/search/subjects') {
      return true;
    }
    if (method != 'GET') {
      return false;
    }
    return path.startsWith('/p1/subjects/') && path.endsWith('/comments') ||
        path.startsWith('/p1/episodes/') && path.endsWith('/comments') ||
        path.startsWith('/p1/characters/') && path.endsWith('/comments');
  }
}
