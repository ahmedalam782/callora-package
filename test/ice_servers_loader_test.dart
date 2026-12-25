import 'dart:io';

import 'package:callora/src/services/ice_servers_loader.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late HttpServer server;
  late IceServersLoader loader;
  var requests = 0;
  var fail = false;

  setUp(() async {
    requests = 0;
    fail = false;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      requests++;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      request.response.statusCode = fail ? 500 : 200;
      request.response.write(
          '{"iceServers":[{"urls":"turn:$requests.test"}],"expiresIn":3600}');
      await request.response.close();
    });
    loader = IceServersLoader(url: 'http://127.0.0.1:${server.port}/ice');
  });

  tearDown(() => server.close(force: true));

  test('a call that asks while the first request is running waits for it',
      () async {
    final both = await Future.wait([loader.get(), loader.get()]);
    expect(requests, 1);
    expect(both[0], both[1]);
    await loader.get();
    expect(requests, 1);
  });

  test('a failed request is tried again', () async {
    fail = true;
    await expectLater(loader.get(), throwsA(isA<HttpException>()));
    fail = false;
    expect(await loader.get(), isNotEmpty);
    expect(requests, 2);
  });

  test('a request that was running at logout is not kept', () async {
    final old = loader.get();
    loader.clear();
    await old;
    await loader.get();
    expect(requests, 2);
  });
}
