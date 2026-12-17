import 'dart:async';

import 'package:alokdalok/services/prefetch_queue.dart';
import 'package:flutter_test/flutter_test.dart';

/// 가짜 네트워크: 요청을 붙잡아 두었다가 시험이 하나씩 풀어 준다.
class FakeNet {
  final List<(String, Completer<String>)> open = [];
  final List<String> started = [];
  int running = 0, peak = 0;

  Future<String> fetch(String url) {
    final c = Completer<String>();
    started.add(url);
    open.add((url, c));
    running++;
    if (running > peak) peak = running;
    return c.future.whenComplete(() => running--);
  }

  void ok(String url) => _take(url).complete('data:$url');
  void fail(String url, [int? status]) =>
      _take(url).completeError(FetchFailure(status));

  Completer<String> _take(String url) {
    final i = open.indexWhere((e) => e.$1 == url);
    return open.removeAt(i).$2;
  }

  /// 열린 요청을 모두 성공시키고, 줄이 다음 것을 시작할 때까지 반복
  Future<void> drain() async {
    while (open.isNotEmpty) {
      for (final (u, _) in open.toList()) {
        ok(u);
      }
      await pump();
    }
  }
}

Future<void> pump() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late FakeNet net;
  late List<Duration> slept;
  PrefetchQueue<String> queue({int max = 4}) => PrefetchQueue<String>(
    net.fetch,
    maxConcurrent: max,
    sleep: (d) async => slept.add(d),
  );

  setUp(() {
    net = FakeNet();
    slept = [];
  });

  test('수백 개를 넣어도 동시에 4개까지만 받는다 (서비스 워커 2개와 합쳐 6개 이하)', () async {
    final q = queue();
    q.prefetch([for (var i = 0; i < 300; i++) 'v$i.mp3'], FetchPriority.game);
    await pump();
    // urgent 자리 하나는 비워 둔다
    expect(net.running, 3);
    await net.drain();
    expect(net.started, hasLength(300));
    expect(net.peak, lessThanOrEqualTo(4));
    expect(q.peak, lessThanOrEqualTo(4));
    expect(q.doneCount, 300);
  });

  test('뒤에서 받는 것(background)은 2개씩, 지금 놀이(game)가 먼저', () async {
    final q = queue();
    q.prefetch(['b1', 'b2', 'b3', 'b4'], FetchPriority.background);
    await pump();
    expect(net.started, ['b1', 'b2']);
    q.prefetch(['g1', 'g2', 'g3'], FetchPriority.game);
    await pump();
    expect(net.started, ['b1', 'b2', 'g1']); // 남은 자리 하나(urgent 자리 빼고)
    net.ok('b1');
    await pump();
    // background 가 끝난 자리는 game 이 먼저 쓴다
    expect(net.started.sublist(3), ['g2']);
    await net.drain();
    expect(net.started.toSet(), {'b1', 'b2', 'b3', 'b4', 'g1', 'g2', 'g3'});
    expect(net.started.indexOf('g3'), lessThan(net.started.indexOf('b3')));
  });

  test('지금 틀 소리(urgent)는 줄 맨 앞으로 끼어들고, 비워 둔 자리로 바로 시작한다', () async {
    final q = queue();
    q.prefetch([for (var i = 0; i < 50; i++) 'g$i'], FetchPriority.game);
    await pump();
    expect(net.running, 3);
    final got = q.get('g40'); // 줄 뒤쪽에 있던 것을 지금 틀어야 함
    await pump();
    expect(net.started.last, 'g40');
    expect(net.running, 4);
    net.ok('g40');
    expect(await got, 'data:g40');
    // 줄에 없던 파일도 바로
    final other = q.get('en/v1.mp3');
    await pump();
    expect(net.started.last, 'en/v1.mp3');
    net.ok('en/v1.mp3');
    expect(await other, 'data:en/v1.mp3');
    await net.drain();
    expect(net.started.where((u) => u == 'g40'), hasLength(1)); // 두 번 받지 않는다
  });

  test('5xx·네트워크 오류는 점점 길게 쉬며 3번까지 다시 받고, 그래도 안 되면 null', () async {
    final q = queue();
    final got = q.get('v1');
    await pump();
    net.fail('v1', 503);
    await pump();
    net.fail('v1'); // 네트워크 오류
    await pump();
    net.fail('v1', 502);
    await pump();
    net.fail('v1', 503);
    expect(await got, isNull);
    expect(net.started.where((u) => u == 'v1'), hasLength(4)); // 처음 + 3번
    expect(slept, [
      const Duration(milliseconds: 600),
      const Duration(milliseconds: 1200),
      const Duration(milliseconds: 2400),
    ]);
    expect(q.failedCount, 1);
  });

  test('다시 받다가 성공하면 기다리던 쪽이 받는다', () async {
    final q = queue();
    final got = q.get('v792.mp3');
    await pump();
    net.fail('v792.mp3', 503);
    await pump();
    net.ok('v792.mp3');
    expect(await got, 'data:v792.mp3');
  });

  test('404 같은 실패는 다시 받지 않는다', () async {
    final q = queue();
    final got = q.get('none');
    await pump();
    net.fail('none', 404);
    expect(await got, isNull);
    expect(net.started, ['none']);
    expect(slept, isEmpty);
  });

  test('끝내 실패한 파일은 미리 받기에 다시 넣지 않지만, 틀 때는 다시 받아 본다', () async {
    final q = queue();
    q.prefetch(['v1'], FetchPriority.background);
    await pump();
    net.fail('v1', 404);
    await pump();
    q.prefetch(['v1'], FetchPriority.background);
    await pump();
    expect(net.started, ['v1']);
    final got = q.get('v1');
    await pump();
    net.ok('v1');
    expect(await got, 'data:v1');
  });

  test('언어가 바뀌면 아직 시작 안 한 background 는 빼고, 받는 중인 것은 마저 받는다', () async {
    final q = queue();
    q.prefetch(['k1', 'k2', 'k3', 'k4'], FetchPriority.background);
    await pump();
    q.drop(FetchPriority.background);
    await net.drain();
    expect(net.started, ['k1', 'k2']);
    expect(q.pendingCount, 0);
  });

  test('받은 결과는 기다리는 사람이 없어도 onDone 으로 알린다', () async {
    final kept = <String, String>{};
    final q = PrefetchQueue<String>(
      net.fetch,
      sleep: (d) async {},
      onDone: (u, v) => kept[u] = v,
    );
    q.prefetch(['a', 'b'], FetchPriority.game);
    await net.drain();
    expect(kept, {'a': 'data:a', 'b': 'data:b'});
    expect(q.isDone('a'), isTrue);
  });
}
