import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/services/weather_service.dart';

void main() {
  test('DailyForecast round-trips optional humidity', () {
    final withHumidity = DailyForecast(
      date: DateTime(2026, 12, 19),
      weatherCode: 2,
      maxTempC: 22,
      minTempC: 16,
      humidity: 86,
    );

    final parsed = DailyForecast.fromJson(withHumidity.toJson());
    expect(parsed, isNotNull);
    expect(parsed!.humidity, 86);
    expect(parsed.maxTempC, 22);
    expect(parsed.minTempC, 16);

    final withoutHumidity = DailyForecast.fromJson(<String, dynamic>{
      'date': '2026-12-20T00:00:00.000',
      'weatherCode': 3,
      'maxTempC': 21,
      'minTempC': 15,
    });
    expect(withoutHumidity, isNotNull);
    expect(withoutHumidity!.humidity, isNull);
  });
}
