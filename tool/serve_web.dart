import 'dart:convert';
import 'dart:io';

import 'package:busbook/msrtc_search.dart';

Future<void> main(List<String> args) async {
  final port = args.isEmpty ? 8081 : int.parse(args.single);
  const search = MsrtcSearch();
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  stdout.writeln('BusBook preview at http://127.0.0.1:$port');
  await for (final request in server) {
    serve(request, search);
  }
}

Future<void> serve(HttpRequest request, MsrtcSearch search) async {
  final response = request.response;
  try {
    if (request.method != 'GET') {
      response.statusCode = HttpStatus.methodNotAllowed;
      return;
    }
    final path = request.uri.path;
    if (path.startsWith('/api/msrtc/')) {
      final origin = request.headers.value('origin');
      final parsedOrigin = origin == null ? null : Uri.tryParse(origin);
      final allowedOrigin = parsedOrigin != null &&
          parsedOrigin.scheme == 'http' &&
          (parsedOrigin.host == 'localhost' || parsedOrigin.host == '127.0.0.1');
      if (origin != null && !allowedOrigin ||
          request.headers.value('sec-fetch-site') == 'cross-site' && !allowedOrigin) {
        response.statusCode = HttpStatus.forbidden;
        return;
      }
      if (allowedOrigin) {
        response.headers.set('Access-Control-Allow-Origin', origin!);
        response.headers.set('Vary', 'Origin');
      }
      if (path == '/api/msrtc/health') {
        response.write('BusBook MSRTC relay');
        return;
      }
      final q = request.uri.queryParameters;
      final Object data;
      if (path == '/api/msrtc/stops') {
        final term = q['q']?.trim() ?? '';
        if (term.length < 2 || term.length > 100) throw const FormatException();
        data = (await search.stops(
          term,
          origin: q['origin'] == 'true',
        )).map((s) => s.toJson()).toList();
      } else if (path == '/api/msrtc/buses') {
        final parts = (q['date'] ?? '').split('/').map(int.parse).toList();
        if (parts.length != 3) throw const FormatException();
        BusStop stop(String prefix) {
          final id = q['${prefix}Id'] ?? '';
          final label = q['${prefix}Label'] ?? '';
          if (!RegExp(r'^\d{1,15}$').hasMatch(id) ||
              label.isEmpty ||
              label.length > 400) {
            throw const FormatException();
          }
          return BusStop(id, label);
        }

        data = (await search.buses(
          stop('from'),
          stop('to'),
          DateTime(parts[2], parts[1], parts[0]),
        )).map((b) => b.fields).toList();
      } else {
        response.statusCode = HttpStatus.notFound;
        return;
      }
      response.headers.contentType = ContentType.json;
      response.headers.set('cache-control', 'no-store');
      response.write(jsonEncode(data));
      return;
    }
    final segments = request.uri.pathSegments;
    if (segments.any(
      (s) =>
          s == '..' || s.contains('\\') || s.contains(':') || s.contains('/'),
    )) {
      response.statusCode = HttpStatus.badRequest;
      return;
    }
    final file = File(
      'build/web/${path == '/' ? 'index.html' : segments.join('/')}',
    );
    if (!await file.exists()) {
      response.statusCode = HttpStatus.notFound;
      return;
    }
    final extension = file.path.split('.').last;
    final mime = switch (extension) {
      'html' => 'text/html; charset=utf-8',
      'js' => 'text/javascript; charset=utf-8',
      'css' => 'text/css; charset=utf-8',
      'json' => 'application/json',
      'wasm' => 'application/wasm',
      'svg' => 'image/svg+xml',
      'png' => 'image/png',
      _ => 'application/octet-stream',
    };
    response.headers.set(HttpHeaders.contentTypeHeader, mime);
    await response.addStream(file.openRead());
  } catch (_) {
    response.statusCode = HttpStatus.badGateway;
  } finally {
    await response.close();
  }
}
