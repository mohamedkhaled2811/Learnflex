import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:learnflex/core/error/failure_mapper.dart';
import 'package:learnflex/core/sidecar/error/sidecar_exception.dart';

class SidecarClient {
  SidecarClient(
    this.port,
    this.token, {
    @visibleForTesting this.requestTimeout,
    @visibleForTesting int? maxConnectionsPerHost,
  }) : _httpClient = HttpClient()
         ..connectionTimeout = const Duration(seconds: 5)
         ..maxConnectionsPerHost = maxConnectionsPerHost;

  final int port;
  final String token;

  final HttpClient _httpClient;
  @visibleForTesting
  final Duration? requestTimeout;
  bool _closed = false;

  Uri _uri(String path) => Uri.parse('http://127.0.0.1:$port$path');

  void _ensureOpen() {
    if (_closed) {
      throw StateError('SidecarClient is closed');
    }
  }

  Never _throwMapped(Object error, StackTrace stackTrace) {
    Error.throwWithStackTrace(toFailure(error) ?? error, stackTrace);
  }

  Future<T> _withinRequestDeadline<T>(
    Future<T> future,
    Duration? timeout,
    String stage,
  ) {
    if (timeout == null) return future;
    return future.timeout(
      timeout,
      onTimeout: () =>
          throw TimeoutException('Timed out waiting for $stage', timeout),
    );
  }

  void _addAuthHeaders(HttpClientRequest request) {
    request.headers.set('Authorization', 'Bearer $token');
  }

  Future<Map<String, dynamic>> send(
    String method,
    String path, [
    Object? body,
  ]) async {
    final elapsed = Stopwatch()..start();
    HttpClientRequest? request;
    HttpClientResponse? response;
    StreamSubscription<String>? responseSubscription;
    var responseBodyComplete = false;

    try {
      _ensureOpen();

      request = await _openRequest(
        method,
        _uri(path),
        _remainingRequestTime(elapsed),
      );
      _addAuthHeaders(request);

      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(body));
      }

      final receivedResponse = await _withinRequestDeadline(
        request.close(),
        _remainingRequestTime(elapsed),
        'response headers',
      );
      response = receivedResponse;
      final responseText = StringBuffer();
      final responseDone = Completer<void>();
      responseSubscription = receivedResponse
          .transform(utf8.decoder)
          .listen(
            responseText.write,
            onError: (Object error, StackTrace stackTrace) {
              if (!responseDone.isCompleted) {
                responseDone.completeError(error, stackTrace);
              }
            },
            onDone: () => responseDone.complete(),
            cancelOnError: true,
          );
      await _withinRequestDeadline(
        responseDone.future,
        _remainingRequestTime(elapsed),
        'the response body',
      );
      responseBodyComplete = true;

      if (receivedResponse.statusCode < 200 ||
          receivedResponse.statusCode >= 300) {
        throw SidecarException.from(
          receivedResponse.statusCode,
          responseText.toString(),
        );
      }

      return jsonDecode(responseText.toString()) as Map<String, dynamic>;
    } catch (error, stackTrace) {
      request?.abort(error, stackTrace);
      try {
        await responseSubscription?.cancel();
      } catch (_) {
        // Preserve the original request error while still attempting cleanup.
      }
      if (response != null && !responseBodyComplete) {
        try {
          final socket = await response.detachSocket();
          socket.destroy();
        } catch (_) {
          // Preserve the original request error if the connection already ended.
        }
      }
      _throwMapped(error, stackTrace);
    } finally {
      elapsed.stop();
    }
  }

  Future<HttpClientRequest> _openRequest(
    String method,
    Uri uri,
    Duration? timeout,
  ) async {
    final openingRequest = _httpClient.openUrl(method, uri);
    try {
      return await _withinRequestDeadline(
        openingRequest,
        timeout,
        'the connection attempt',
      );
    } on TimeoutException {
      // openUrl may finish after Future.timeout stops waiting. Abort that
      // request if it eventually becomes available.
      unawaited(
        openingRequest.then<void>(
          (lateRequest) => lateRequest.abort(),
          onError: (Object _, StackTrace _) {},
        ),
      );
      rethrow;
    }
  }

  Duration? _remainingRequestTime(Stopwatch elapsed, [Duration? timeout]) {
    final budget = timeout ?? requestTimeout;
    if (budget == null) return null;

    final remaining = budget - elapsed.elapsed;
    if (remaining <= Duration.zero) {
      throw TimeoutException('Sidecar request timed out', budget);
    }
    return remaining;
  }

  /// Server-Sent Events from [path], one decoded JSON object per `data:` line.
  // The sidecar emits each event's JSON on one `data:` line.
  /// A GET, or a POST with a JSON [body].
  Stream<Map<String, dynamic>> events(String path, {Object? body}) {
    HttpClientRequest? request;
    HttpClientResponse? response;
    StreamSubscription<String>? responseSubscription;
    var cancelled = false;
    var responseComplete = false;
    Future<void>? cleanupFuture;

    Future<void> cleanup() => cleanupFuture ??= () async {
      if (responseComplete) return;
      request?.abort();
      try {
        await responseSubscription?.cancel();
      } catch (_) {
        // The response may already have closed while cancellation was running.
      }
      final activeResponse = response;
      if (activeResponse != null) {
        await _discardResponse(activeResponse);
      }
    }();

    late final StreamController<Map<String, dynamic>> controller;

    void emitError(Object error, StackTrace stackTrace) {
      if (cancelled || controller.isClosed) return;
      controller.addError(toFailure(error) ?? error, stackTrace);
      unawaited(
        cleanup().whenComplete(() async {
          responseComplete = true;
          if (!controller.isClosed) await controller.close();
        }),
      );
    }

    Future<void> start() async {
      try {
        _ensureOpen();
        request = await _httpClient.openUrl(
          body == null ? 'GET' : 'POST',
          _uri(path),
        );
        if (cancelled) {
          request!.abort();
          return;
        }
        _addAuthHeaders(request!);
        if (body != null) {
          request!.headers.contentType = ContentType.json;
          request!.write(jsonEncode(body));
        }

        response = await request!.close();
        if (cancelled) {
          await _discardResponse(response!);
          return;
        }
        if (response!.statusCode < 200 || response!.statusCode >= 300) {
          final text = await response!.transform(utf8.decoder).join();
          responseComplete = true;
          throw SidecarException.from(response!.statusCode, text);
        }

        final lines = response!
            .transform(utf8.decoder)
            .transform(const LineSplitter());
        responseSubscription = lines.listen(
          (line) {
            if (!line.startsWith('data:') || controller.isClosed) return;
            try {
              controller.add(
                jsonDecode(line.substring(5)) as Map<String, dynamic>,
              );
            } catch (error, stackTrace) {
              emitError(error, stackTrace);
            }
          },
          onError: (Object error, StackTrace stackTrace) =>
              emitError(error, stackTrace),
          onDone: () {
            responseComplete = true;
            if (!controller.isClosed) unawaited(controller.close());
          },
          cancelOnError: true,
        );
      } catch (error, stackTrace) {
        emitError(error, stackTrace);
      }
    }

    controller = StreamController<Map<String, dynamic>>(
      onListen: () => unawaited(start()),
      onCancel: () async {
        cancelled = true;
        await cleanup();
      },
    );
    return controller.stream;
  }

  Future<void> _discardResponse(HttpClientResponse response) async {
    try {
      final socket = await response.detachSocket();
      socket.destroy();
    } catch (_) {
      // The connection may already have closed.
    }
  }

  // One request; the launcher owns the retry policy.
  Future<bool> checkHealth({
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final elapsed = Stopwatch()..start();
    HttpClientRequest? request;
    HttpClientResponse? response;
    StreamSubscription<List<int>>? responseSubscription;
    var responseBodyComplete = false;

    try {
      _ensureOpen();
      request = await _openRequest(
        'GET',
        _uri('/health'),
        _remainingRequestTime(elapsed, timeout),
      );
      _addAuthHeaders(request);

      final healthResponse = await _withinRequestDeadline(
        request.close(),
        _remainingRequestTime(elapsed, timeout),
        'health response headers',
      );
      response = healthResponse;
      final responseDone = Completer<void>();
      responseSubscription = healthResponse.listen(
        (_) {},
        onError: (Object error, StackTrace stackTrace) {
          if (!responseDone.isCompleted) {
            responseDone.completeError(error, stackTrace);
          }
        },
        onDone: () => responseDone.complete(),
        cancelOnError: true,
      );
      await _withinRequestDeadline(
        responseDone.future,
        _remainingRequestTime(elapsed, timeout),
        'health response body',
      );
      responseBodyComplete = true;

      return healthResponse.statusCode == HttpStatus.ok;
    } catch (error, stackTrace) {
      request?.abort(error, stackTrace);
      try {
        await responseSubscription?.cancel();
      } catch (_) {
        // Preserve the original health-check error while attempting cleanup.
      }
      if (response != null && !responseBodyComplete) {
        await _discardResponse(response);
      }
      _throwMapped(error, stackTrace);
    } finally {
      elapsed.stop();
    }
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _httpClient.close(force: true);
  }
}
