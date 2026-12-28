import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:facedeliver/core/network/api_client.dart';
import 'package:facedeliver/core/network/api_exception.dart';
import 'package:facedeliver/widgets/server_starting_banner.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.replies);

  final List<ResponseBody Function()> replies;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final index = requests.length - 1;
    return replies[index < replies.length ? index : replies.length - 1]();
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, Map<String, dynamic> body) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        'content-type': ['application/json'],
      },
    );

ResponseBody _hostBlock() => ResponseBody.fromString(
  'Too Many Requests',
  429,
  headers: {
    'content-type': ['text/plain'],
    'x-render-routing': ['hibernate-rate-limited'],
  },
);

(ApiClient, _Adapter) _client(List<ResponseBody Function()> replies) {
  final adapter = _Adapter(replies);
  final dio = Dio()..httpClientAdapter = adapter;
  final api = ApiClient(
    dio: dio,
    wakeRetryDelays: const [Duration.zero, Duration.zero, Duration.zero],
  );
  return (api, adapter);
}

void main() {
  test('waits for a sleeping server, then signs in', () async {
    final (api, adapter) = _client([
      _hostBlock,
      () => _json(503, {
        'error': 'The service is starting or temporarily unavailable.',
      }),
      () => _json(200, {'token': 't'}),
    ]);
    final seen = <bool>[];
    api.serverStarting.addListener(() => seen.add(api.serverStarting.value));

    expect(await api.post('/auth/login', body: {'email': 'a'}), {'token': 't'});
    expect(adapter.requests, hasLength(3));
    expect(seen, [true, false]);
  });

  test('gives up with a clear message', () async {
    final (api, adapter) = _client([_hostBlock]);
    await expectLater(
      api.get('/auth/me'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          contains('server is starting'),
        ),
      ),
    );
    expect(adapter.requests, hasLength(4));
    expect(api.serverStarting.value, isFalse);
  });

  test("does not repeat the API's own refusals", () async {
    for (final status in [429, 503]) {
      final (api, adapter) = _client([
        () => _json(status, {'error': 'No.'}),
      ]);
      await expectLater(
        api.post('/auth/login'),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'No.')),
      );
      expect(adapter.requests, hasLength(1));
    }
  });

  test('put sends the sign-in token', () async {
    final (api, adapter) = _client([() => _json(200, {})]);
    api.tokenProvider = () => 'abc';
    await api.put('/auth/me/password', body: {'newPassword': 'x'});
    expect(adapter.requests.single.headers['Authorization'], 'Bearer abc');
  });

  test('wakes the server at /health, outside /api', () async {
    final (api, adapter) = _client([() => _json(200, {})]);
    await api.wakeServer();
    expect(adapter.requests.single.uri.path, '/health');
  });

  testWidgets('banner shows only while starting', (tester) async {
    final starting = ValueNotifier(false);
    await tester.pumpWidget(
      MaterialApp(
        home: Stack(children: [ServerStartingBanner(starting: starting)]),
      ),
    );
    expect(find.textContaining('Starting the server'), findsNothing);
    starting.value = true;
    await tester.pump();
    expect(find.textContaining('Starting the server'), findsOneWidget);
  });
}
