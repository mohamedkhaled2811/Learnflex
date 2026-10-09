// app/lib/core/sidecar/sidecar_client.dart

import 'dart:convert';
import 'dart:io';

import 'package:learnflex/core/sidecar/sidecar_exception.dart';

class SidecarClient {
  const SidecarClient(this.port, this.token);

  final int port;
  final String token;
  Uri _uri(String path) => Uri.parse('http://127.0.0.1:$port$path');

  void _addAuthHeaders(HttpClientRequest request) {
    request.headers.set('Authorization', 'Bearer $token');
  }

  Future<Map<String, dynamic>> send(
    String method,
    String path, [
    Object? body,
  ]) async {
    final client = HttpClient();
    try {
      final request = await client.openUrl(method, _uri(path));
      _addAuthHeaders(request);

      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(body));
      }

      final response = await request.close();
      final text = await response.transform(utf8.decoder).join();

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw SidecarException.from(response.statusCode, text);
      }

      return jsonDecode(text) as Map<String, dynamic>;
    } finally {
      client.close(force: true);
    }
  }

  /// Server-Sent Events from [path], one decoded JSON object per `data:` line.
  // ponytail: single-line `data:` only; the sidecar always sends one JSON line per event.
  /// A GET, or a POST with a JSON [body].
  Stream<Map<String, dynamic>> events(String path, {Object? body}) async* {
    final client = HttpClient();
    try {
      final request = await client.openUrl(
        body == null ? 'GET' : 'POST',
        _uri(path),
      );
      _addAuthHeaders(request);
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(body));
      }
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw SidecarException.from(
          response.statusCode,
          await response.transform(utf8.decoder).join(),
        );
      }
      final lines = response
          .transform(utf8.decoder)
          .transform(const LineSplitter());
      await for (final line in lines) {
        if (line.startsWith('data:')) {
          yield jsonDecode(line.substring(5)) as Map<String, dynamic>;
        }
      }
    } finally {
      client.close(force: true);
    }
  }

  // One request; the launcher owns the retry policy.
  Future<bool> checkHealth() async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(_uri('/health'));
      _addAuthHeaders(request);

      final response = await request.close();
      await response.drain<void>();

      return response.statusCode == HttpStatus.ok;
    } finally {
      client.close(force: true);
    }
  }
}
