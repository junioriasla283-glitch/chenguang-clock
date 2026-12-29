import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/utils/minute_trigger_gate.dart';

void main() {
  group('MinuteTriggerGate', () {
    test('允许目标分钟第 59 秒的首次检查，且同一分钟不重复触发', () {
      final gate = MinuteTriggerGate();
      final lateTick = DateTime(2026, 12, 18, 10, 0, 59);

      expect(gate.shouldTrigger(lateTick), isTrue);
      expect(gate.shouldTrigger(DateTime(2026, 12, 18, 10, 0, 59)), isFalse);
      expect(gate.shouldTrigger(DateTime(2026, 12, 18, 10, 0, 58)), isFalse);
    });

    test('进入下一分钟后重新允许一次', () {
      final gate = MinuteTriggerGate();

      expect(gate.shouldTrigger(DateTime(2026, 12, 18, 10, 0, 1)), isTrue);
      expect(gate.shouldTrigger(DateTime(2026, 12, 18, 10, 0, 30)), isFalse);
      expect(gate.shouldTrigger(DateTime(2026, 12, 18, 10, 1, 0)), isTrue);
    });

    test('reset 后同一分钟可重新评估', () {
      final gate = MinuteTriggerGate();
      final time = DateTime(2026, 12, 18, 10, 0, 10);

      expect(gate.shouldTrigger(time), isTrue);
      gate.reset();
      expect(gate.shouldTrigger(time), isTrue);
    });
  });
}
