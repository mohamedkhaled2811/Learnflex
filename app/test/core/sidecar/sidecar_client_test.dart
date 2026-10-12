import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';

void main() {
  group('SidecarClient request lifecycle', () {
    late HttpServer server;
    late SidecarClient client;
    late StreamSubscription<HttpRequest> requests;
    late Completer<void> bodyStarted;
    late Completer<void> headersRequestReceived;
    late Completer<void> holdHeadersOpen;
    late Completer<void> holdResponseOpen;
    late Completer<void> healthBodyStarted;
    late Completer<void> holdHealthResponseOpen;
    late Completer<void> eventReceived;
    late Completer<void> holdEventsOpen;
    late List<int?> okRemotePorts;

    setUp(() async {
      bodyStarted = Completer<void>();
      headersRequestReceived = Completer<void>();
      holdHeadersOpen = Completer<void>();
      holdResponseOpen = Completer<void>();
      healthBodyStarted = Completer<void>();
      holdHealthResponseOpen = Completer<void>();
      eventReceived = Completer<void>();
      holdEventsOpen = Completer<void>();
      okRemotePorts = <int?>[];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      client = SidecarClient(
        server.port,
        'test-token',
        requestTimeout: const Duration(milliseconds: 100),
        maxConnectionsPerHost: 1,
      );
      requests = server.listen((request) async {
        if (request.uri.path == '/stall-headers') {
          headersRequestReceived.complete();
          await holdHeadersOpen.future;
          return;
        }

        if (request.uri.path == '/stall-body') {
          request.response.headers.contentType = ContentType.json;
          request.response.write('{"partial":');
          await request.response.flush();
          bodyStarted.complete();
          await holdResponseOpen.future;
          return;
        }

        if (request.uri.path == '/events') {
          request.response.headers.contentType = ContentType(
            'text',
            'event-stream',
          );
          request.response.headers.chunkedTransferEncoding = true;
          request.response.bufferOutput = false;
          request.response.add(utf8.encode('data: {"tick":1}\n\n'));
          await request.response.flush();
          await holdEventsOpen.future;
          return;
        }

        if (request.uri.path == '/health') {
          request.response.headers.contentType = ContentType.json;
          request.response.write('{"ready":');
          await request.response.flush();
          healthBodyStarted.complete();
          await holdHealthResponseOpen.future;
          return;
        }

        if (request.uri.path == '/events-multi') {
          request.response.headers.contentType = ContentType(
            'text',
            'event-stream',
          );
          request.response.headers.chunkedTransferEncoding = true;
          request.response.bufferOutput = false;
          // An SSE comment and `event:` line carry no payload, and the second
          // record is written in two pieces, so a decoder that read whole
          // chunks would drop or truncate it.
          request.response.add(utf8.encode(': keep-alive\n\n'));
          request.response.add(utf8.encode('event: progress\n'));
          request.response.add(utf8.encode('data: {"tick":1}\n\n'));
          await request.response.flush();
          request.response.add(utf8.encode('data: {"ti'));
          await request.response.flush();
          request.response.add(utf8.encode('ck":2}\n\n'));
          await request.response.close();
          return;
        }

        okRemotePorts.add(request.connectionInfo?.remotePort);
        request.response.headers.contentType = ContentType.json;
        request.response.write('{"ok":true}');
        await request.response.close();
      });
    });

    tearDown(() async {
      if (!holdResponseOpen.isCompleted) holdResponseOpen.complete();
      if (!holdHeadersOpen.isCompleted) holdHeadersOpen.complete();
      if (!holdHealthResponseOpen.isCompleted) {
        holdHealthResponseOpen.complete();
      }
      client.close();
      await requests.cancel();
      await server.close(force: true);
    });

    test(
      'times out while waiting for response headers and frees the connection',
      () async {
        final send = expectLater(
          client.send('GET', '/stall-headers'),
          throwsA(
            isA<NetworkFailure>().having(
              (failure) => failure.message,
              'message',
              contains('response headers'),
            ),
          ),
        );

        await headersRequestReceived.future;
        await send;
        expect(await client.send('GET', '/ok'), {'ok': true});
      },
    );

    test('close is idempotent', () async {
      client.close();
      expect(client.close, returnsNormally);
    });

    test(
      'times out a stalled body and frees the connection for another request',
      () async {
        final send = expectLater(
          client.send('GET', '/stall-body'),
          throwsA(isA<NetworkFailure>()),
        );

        await bodyStarted.future;
        await send;
        expect(await client.send('GET', '/ok'), {'ok': true});
      },
    );

    test(
      'cancels only the SSE response and leaves the client usable',
      () async {
        final subscription = client.events('/events').listen((event) {
          expect(event, {'tick': 1});
          eventReceived.complete();
        });

        await eventReceived.future.timeout(const Duration(seconds: 2));
        await subscription.cancel().timeout(const Duration(seconds: 2));
        expect(await client.send('GET', '/ok'), {'ok': true});
      },
    );

    test('bounds and releases a timed-out health check', () async {
      final healthCheck = expectLater(
        client.checkHealth(timeout: const Duration(milliseconds: 100)),
        throwsA(isA<NetworkFailure>()),
      );

      await healthBodyStarted.future;
      await healthCheck;
      expect(await client.send('GET', '/ok'), {'ok': true});
    });

    test('reuses one connection for sequential sends', () async {
      final reused = SidecarClient(server.port, 'test-token');
      addTearDown(reused.close);

      expect(await reused.send('GET', '/ok'), {'ok': true});
      expect(await reused.send('GET', '/ok'), {'ok': true});
      expect(await reused.send('GET', '/ok'), {'ok': true});

      // A remote port identifies the client half of one TCP connection, so
      // three requests from one port travelled on one connection. A client that
      // built and closed an HttpClient per request cannot produce that.
      expect(okRemotePorts, hasLength(3));
      expect(okRemotePorts.toSet(), hasLength(1));
      expect(okRemotePorts.first, isNotNull);
      // Kept for the next request instead of closed after each one.
      expect(server.connectionsInfo().total, 1);
    });

    test('decodes every event, even one split across chunks', () async {
      // The first record is preceded by SSE framing lines and the second is
      // written in two pieces, so a decoder reading whole chunks loses it.
      expect(await client.events('/events-multi').toList(), [
        {'tick': 1},
        {'tick': 2},
      ]);
    });

    test('rejects later calls and streams once closed', () async {
      client.close();

      // Fail fast on the client's own state instead of reconnecting or waiting.
      await expectLater(client.send('GET', '/ok'), throwsA(isA<StateError>()));
      await expectLater(client.checkHealth(), throwsA(isA<StateError>()));
      await expectLater(
        client.events('/events').toList(),
        throwsA(isA<StateError>()),
      );
    });
  });
}
