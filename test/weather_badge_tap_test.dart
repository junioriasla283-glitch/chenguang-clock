import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oled_landscape_clock/services/weather_service.dart';
import 'package:oled_landscape_clock/widgets/micro_weather_icon.dart';
import 'package:oled_landscape_clock/widgets/weather_badge.dart';

void main() {
  testWidgets('WeatherBadge separates weather icon and information taps', (
    tester,
  ) async {
    var iconTaps = 0;
    var infoTaps = 0;

    final data = WeatherData(
      city: '深圳市',
      temperatureC: 17,
      humidity: 86,
      weatherCode: 104,
      condition: '多云',
      updatedAt: DateTime(2026, 12, 19, 2, 32),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WeatherBadge(
            data: data,
            scale: 1,
            isDark: true,
            redNightVision: false,
            powerSavingMode: false,
            onIconTap: (_) => iconTaps++,
            onInfoTap: () => infoTaps++,
          ),
        ),
      ),
    );

    await tester.tap(find.byType(MicroWeatherIcon));
    expect(iconTaps, 1);
    expect(infoTaps, 0);

    await tester.tap(find.text('深圳市'));
    expect(infoTaps, 1);
    expect(iconTaps, 1);

    await tester.tap(find.text('86%'));
    expect(infoTaps, 2);
    expect(iconTaps, 1);
  });
}
