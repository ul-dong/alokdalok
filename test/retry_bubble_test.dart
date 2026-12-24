import 'package:flutter_test/flutter_test.dart';
import 'package:alokdalok/games/common/retry_bubble.dart';

void main() {
  testWidgets('"다시 찾아볼까요?"는 3초 뒤 지운다', (t) async {
    {
      final r = RetryBubble();
      var cleared = 0;
      r.start(() => cleared++);
      await t.pump(const Duration(milliseconds: 2900));
      expect(cleared, 0);
      await t.pump(const Duration(milliseconds: 200));
      expect(cleared, 1);
    }
  });

  testWidgets('다시 틀리면 3초를 처음부터 다시 잰다', (t) async {
    {
      final r = RetryBubble();
      var cleared = 0;
      r.start(() => cleared++);
      await t.pump(const Duration(seconds: 2));
      r.start(() => cleared++);
      await t.pump(const Duration(seconds: 2));
      expect(cleared, 0);
      await t.pump(const Duration(seconds: 2));
      expect(cleared, 1);
    }
  });

  testWidgets('화면을 떠나면(cancel) 지우지 않는다', (t) async {
    {
      final r = RetryBubble();
      var cleared = 0;
      r.start(() => cleared++);
      r.cancel();
      await t.pump(const Duration(seconds: 5));
      expect(cleared, 0);
    }
  });
}
