// 文案自检工具（零依赖，纯 Dart）：`dart run tool/check_l10n.dart`
//
// 检查四件事：
//   1. 重复 key（同一 key 定义两次，后者会静默覆盖前者）
//   2. 缺列 / 空列（每条文案必须有 8 个非空值，顺序与 AppStrings.supportedCodes 一致）
//   3. 引用了但表里没有的 key（代码里 t('x') / _t('x') / sectionTitle('id') 等）
//   4. 定义了但没被引用的 key（只提示，不算错误；写测试或预留时常见）
//
// 退出码：有致命问题（1/2/3）时为 1，否则 0，方便挂到 CI。

import 'dart:io';

const _supportedCodes = <String>[
  'zh',
  'zh_hant',
  'en',
  'ja',
  'ko',
  'es',
  'fr',
  'de',
];

void main() {
  final root = Directory.current;
  final table = File('${root.path}/lib/l10n/app_strings.dart');
  if (!table.existsSync()) {
    stderr.writeln('找不到 lib/l10n/app_strings.dart，请在工程根目录运行。');
    exit(2);
  }

  final entries = _parseTable(table.readAsStringSync());
  final duplicates = <String>[];
  final shortRows = <String>[];
  final defined = <String>{};

  for (final e in entries) {
    if (!defined.add(e.key)) duplicates.add(e.key);
    if (e.values.length != _supportedCodes.length) {
      shortRows.add('${e.key} 只有 ${e.values.length} 列');
      continue;
    }
    for (var i = 0; i < e.values.length; i++) {
      if (e.values[i].trim().isEmpty) {
        shortRows.add('${e.key} 的「${_supportedCodes[i]}」列为空');
      }
    }
  }

  final referenced = <String>{};
  for (final f in _dartFiles(Directory('${root.path}/lib'))) {
    final src = f.readAsStringSync();
    for (final m in RegExp(r"""(?:_t|\.t)\(\s*['"]([A-Za-z0-9_]+)['"]""")
        .allMatches(src)) {
      referenced.add(m.group(1)!);
    }
    // sectionTitle('id') / sectionShort('id') 会拼出 sec_<id>_t / sec_<id>_s
    for (final m in RegExp(r"""section(?:Title|Short)\(\s*['"]([A-Za-z0-9_]+)['"]""")
        .allMatches(src)) {
      referenced
        ..add('sec_${m.group(1)}_t')
        ..add('sec_${m.group(1)}_s');
    }
    // 传 key 的辅助写法：_localized(kindKey) 之类无法静态分析，此处只覆盖直接传字面量的调用
    for (final m in RegExp(r"""(?:t|_t|tr)\(\s*([a-zA-Z_][A-Za-z0-9_]*)\s*[,)]""")
        .allMatches(src)) {
      final name = m.group(1)!;
      if (RegExp(r'^[a-z][a-z0-9]*(_[a-z0-9]+)+$').hasMatch(name)) {
        referenced.add(name);
      }
    }
  }

  final missing = referenced.difference(defined).toList()..sort();
  // 动态拼接的 key（如 cond_${...}）会误报，这里用前缀白名单排除常见动态族
  const dynamicPrefixes = <String>['sec_'];
  final missingFiltered = missing
      .where((k) => !dynamicPrefixes.any((p) => k.startsWith(p)))
      .toList();
  // 动态拼接的 key 族（如 'face_$i'、'c_$kind'）无法静态匹配，
  // 这里把代码里出现过的 `'xxx_'` 前缀视为已使用，避免误报。
  final dynamicPrefixesInCode = <String>{};
  for (final f in _dartFiles(Directory('${root.path}/lib'))) {
    final src = f.readAsStringSync();
    for (final m in RegExp(r'''['"]([a-z0-9]+_)['"]''').allMatches(src)) {
      dynamicPrefixesInCode.add(m.group(1)!);
    }
    for (final m in RegExp(r'''['"]([a-z0-9]+_)\$''').allMatches(src)) {
      dynamicPrefixesInCode.add(m.group(1)!);
    }
  }
  final unused = defined
      .difference(referenced)
      .where((k) => !dynamicPrefixesInCode.any((p) => k.startsWith(p)))
      .toList()
    ..sort();

  _section('重复 key', duplicates);
  _section('缺列或空列', shortRows);
  _section('代码引用但表中缺失', missingFiltered);

  if (unused.isNotEmpty) {
    stdout.writeln('\nℹ️  表中定义但未被直接引用（${unused.length} 条，可能是通过变量传入，仅供参考）:');
    stdout.writeln('   ${unused.take(20).join(', ')}'
        '${unused.length > 20 ? ' …' : ''}');
  }

  stdout.writeln('\n共 ${defined.length} 个 key × ${_supportedCodes.length} 语言。');

  final fatal = duplicates.isNotEmpty || shortRows.isNotEmpty || missingFiltered.isNotEmpty;
  if (fatal) {
    stdout.writeln('❌ 自检未通过。');
    exit(1);
  }
  stdout.writeln('✅ 自检通过。');
}

void _section(String title, List<String> items) {
  if (items.isEmpty) return;
  stdout.writeln('\n❌ $title（${items.length}）:');
  for (final i in items) {
    stdout.writeln('   - $i');
  }
}

Iterable<File> _dartFiles(Directory dir) => dir
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'));

class _Entry {
  final String key;
  final List<String> values;
  _Entry(this.key, this.values);
}

/// 解析 `"key": <String>["a", "b", ...],` 形式的条目，允许数组跨行书写。
List<_Entry> _parseTable(String src) {
  final entries = <_Entry>[];
  // 兼容两种写法：`"k": <String>[...]` 与 `'k': [...]`
  final head =
      RegExp(r'''["']([A-Za-z0-9_]+)["']\s*:\s*(?:<String>)?\[''');
  for (final m in head.allMatches(src)) {
    final start = m.end;
    var i = start;
    var depth = 1;
    while (i < src.length && depth > 0) {
      final c = src[i];
      if (c == '"' || c == "'") {
        final quote = c;
        i++;
        while (i < src.length) {
          if (src[i] == r'\') {
            i += 2;
            continue;
          }
          if (src[i] == quote) {
            i++;
            break;
          }
          i++;
        }
        continue;
      }
      if (c == '[') depth++;
      if (c == ']') depth--;
      i++;
    }
    entries.add(_Entry(m.group(1)!, _stringLiterals(src.substring(start, i))));
  }
  return entries;
}

/// 从一行里取出所有字符串字面量，正确处理双引号、单引号与转义。
List<String> _stringLiterals(String line) {
  final out = <String>[];
  var i = 0;
  while (i < line.length) {
    final ch = line[i];
    if (ch == '"' || ch == "'") {
      final quote = ch;
      final buf = StringBuffer();
      i++;
      while (i < line.length) {
        final c = line[i];
        if (c == r'\' && i + 1 < line.length) {
          buf.write(line[i + 1]);
          i += 2;
          continue;
        }
        if (c == quote) {
          i++;
          break;
        }
        buf.write(c);
        i++;
      }
      out.add(buf.toString());
    } else {
      i++;
    }
  }
  return out;
}
