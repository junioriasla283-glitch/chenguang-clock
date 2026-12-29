import 'package:intl/intl.dart';
import 'package:lunar/lunar.dart';

import '../l10n/app_strings.dart';

class DateInfo {
  final String weekday;
  final String lunarDate;
  final String gregorianDate;
  final String? solarTermOrFestival;
  final int yearProgressPercent;

  const DateInfo({
    required this.weekday,
    required this.lunarDate,
    required this.gregorianDate,
    required this.yearProgressPercent,
    this.solarTermOrFestival,
  });
}

class DateFormatter {
  /// 中文环境回退用的星期名。
  static const _weekdaysZh = [
    '星期一',
    '星期二',
    '星期三',
    '星期四',
    '星期五',
    '星期六',
    '星期日',
  ];

  static String formatTime(
    DateTime now, {
    required bool is24Hour,
    required bool showSeconds,
  }) {
    int hour = now.hour;
    if (!is24Hour) {
      hour = hour % 12;
      if (hour == 0) hour = 12;
    }

    final hh = hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');

    if (showSeconds) {
      final ss = now.second.toString().padLeft(2, '0');
      return '$hh:$mm:$ss';
    }
    return '$hh:$mm';
  }

  static String formatPeriod(DateTime now) {
    return now.hour < 12 ? 'AM' : 'PM';
  }

  /// 构建日期信息。[languageCode] 决定星期与公历格式，并控制是否显示农历。
  /// 非中文界面只显示公历与星期，避免出现中文农历术语。
  static DateInfo buildDateInfo(DateTime date, {String languageCode = 'zh'}) {
    final code = AppStrings.normalize(languageCode);
    final isChinese = code == 'zh' || code == 'zh_hant';
    final intlName = AppStrings.intlLocaleName(code);

    String weekday;
    String gregorianText;
    try {
      weekday = DateFormat.EEEE(intlName).format(date);
      gregorianText = DateFormat.yMMMMd(intlName).format(date);
    } catch (_) {
      // 数据缺失时回退中文格式，保证界面不出现空白日期。
      weekday = _weekdaysZh[date.weekday - 1];
      gregorianText = '${date.year}年${date.month}月${date.day}日';
    }

    var lunarText = '';
    String? tags;
    if (isChinese) {
      final lunar = Lunar.fromDate(date);
      final solar = Solar.fromDate(date);
      final yearGanZhi = lunar.getYearInGanZhi();
      final monthCn = lunar.getMonthInChinese();
      final dayCn = lunar.getDayInChinese();
      lunarText = '农历$yearGanZhi年$monthCn月$dayCn';

      final collected = <String>[];
      final jieQi = lunar.getJieQi();
      if (jieQi.isNotEmpty) {
        collected.add(jieQi);
      }
      final lunarFestivals = lunar.getFestivals();
      if (lunarFestivals.isNotEmpty) {
        collected.add(lunarFestivals.first);
      } else {
        final solarFestivals = solar.getFestivals();
        if (solarFestivals.isNotEmpty) {
          collected.add(solarFestivals.first);
        }
      }
      if (collected.isNotEmpty) tags = collected.join(' · ');
    }

    final startOfYear = DateTime(date.year, 1, 1);
    final nextYear = DateTime(date.year + 1, 1, 1);
    final totalDays = nextYear.difference(startOfYear).inDays;
    final passedDays = date.difference(startOfYear).inDays + 1;
    final progress = ((passedDays / totalDays) * 100).round().clamp(1, 100);

    return DateInfo(
      weekday: weekday,
      lunarDate: lunarText,
      gregorianDate: gregorianText,
      yearProgressPercent: progress,
      solarTermOrFestival: tags,
    );
  }
}
