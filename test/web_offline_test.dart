import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 웹 오프라인 목록(tool/web_offline_list.py)과 서비스 워커(web/offline_sw.js)의 약속.
void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('alok_offline'));
  tearDown(() => dir.deleteSync(recursive: true));

  void write(String name, String text) => File('${dir.path}/$name')
    ..createSync(recursive: true)
    ..writeAsStringSync(text);

  Map<String, dynamic> build() {
    final r = Process.runSync('python3', [
      'tool/web_offline_list.py',
      dir.path,
      'web/offline_sw.js',
    ]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    return jsonDecode(
      File('${dir.path}/offline_files.json').readAsStringSync(),
    );
  }

  test('목록: files 는 이름 배열(옛 워커 호환), sha256 은 같은 순서의 파일 해시', () {
    write('index.html', '처음');
    write('assets/a.mp3', '소리');
    write('canvaskit/skwasm.wasm', '안 씀');
    final list = build();
    expect(list['files'], ['assets/a.mp3', 'index.html']);
    expect(list['sha256'], [
      'd13cec79f66edb6aa0c5bfa36070ea80a2d2cc133337385eb1d614aafa27f154', // 소리
      '91390eadfad43d09c4585d2ee3b2e8d5e9682755241851afb6cc5a4f54c56ae8', // 처음
    ]);
  });

  test('친구 그림(assets/chars)도 오프라인 목록에 들어간다', () {
    write('index.html', '처음');
    write('assets/assets/chars/tiger.webp', '호랑이');
    write('assets/assets/chars/trex_sit.webp', '티라노');
    final files = build()['files'] as List;
    expect(files, contains('assets/assets/chars/tiger.webp'));
    expect(files, contains('assets/assets/chars/trex_sit.webp'));
  });

  test('워커에 빌드 번호가 들어가고, 내용이 바뀔 때만 번호가 바뀐다', () {
    write('index.html', '처음');
    final first = build()['version'];
    final sw = File('${dir.path}/offline_sw.js').readAsStringSync();
    expect(sw, contains("const BUILD = '$first';"));
    expect(build()['version'], first);
    write('index.html', '다음');
    expect(build()['version'], isNot(first));
  });

  test('Flutter 기본 워커 자리에는 스스로 등록을 지우는 작은 워커를 둔다 (목록에는 넣지 않음)', () {
    write('index.html', '처음');
    write('flutter_service_worker.js', '');
    final list = build();
    expect(list['files'], isNot(contains('flutter_service_worker.js')));
    final stub = File('${dir.path}/flutter_service_worker.js').readAsStringSync();
    expect(stub, contains('self.registration.unregister()'));
    expect(stub, isNot(contains('navigate(')));
  });

  test('워커는 모든 캐시를 뒤지지 않는다 (버전 섞임 방지)', () {
    final sw = File('web/offline_sw.js').readAsStringSync();
    expect(sw, isNot(contains('caches.match(')));
    expect(sw, isNot(contains('location.reload')));
  });
}
