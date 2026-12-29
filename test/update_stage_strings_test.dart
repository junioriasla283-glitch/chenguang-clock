import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oled_landscape_clock/l10n/app_strings.dart';

/// 下载过程中要让用户看得见“现在在干嘛”，每个阶段都得有八种语言的完整文案，
/// 缺一种就会有人看到空的提示行。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final String key in <String>[
    'upd_checking',
    'upd_probing',
    'upd_downloading',
    'upd_verifying',
    'upd_installing',
  ]) {
    test('$key 八种语言都有非空文案', () {
      for (final String code in AppStrings.supportedCodes) {
        final String text = AppStrings(code).t(
          key,
          <String, String>{'percent': '7'},
        );
        expect(text.trim(), isNotEmpty, reason: '$key 缺 $code 文案');
        expect(text.contains(key), isFalse, reason: '$key 在 $code 下没翻译');
      }
    });
  }
}
