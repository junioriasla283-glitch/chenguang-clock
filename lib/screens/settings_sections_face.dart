part of 'settings_screen.dart';

/// 设置页「_settingsFace」板块的界面代码（拆分自原 build() 的连续片段）。

extension _SettingsSectionFace on _SettingsScreenState {
/// 2. 表盘与个性信息
  List<Widget> _settingsFace({
    required Color cardBg,
    required Color fgColor,
    required Color dividerColor,
  }) {
    return <Widget>[
      // 2. 表盘与个性信息
      _buildSection(
        id: 'face',
        icon: Icons.watch_later_rounded,
        accent: const Color(0xFFF59E0B),
        cardBg: cardBg,
        borderColor: dividerColor,
        titleColor: fgColor,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              16,
              14,
              16,
              10,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSubHeader(
                  Icons.watch_rounded,
                  const Color(0xFFF59E0B),
                  _t('s_face_style_title'),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(_t('s_face_modern_mono')),
                      selected: _current.fontStyle == 0,
                      onSelected: (_) => _update(
                        _current.copyWith(fontStyle: 0),
                      ),
                    ),
                    ChoiceChip(
                      label: Text(_t('s_face_thin')),
                      selected: _current.fontStyle == 1,
                      onSelected: (_) => _update(
                        _current.copyWith(fontStyle: 1),
                      ),
                    ),
                    ChoiceChip(
                      label: Text(_t('s_face_seven_seg')),
                      selected: _current.fontStyle == 2,
                      onSelected: (_) => _update(
                        _current.copyWith(fontStyle: 2),
                      ),
                    ),
                    ChoiceChip(
                      label: Text(_t('s_face_flip')),
                      selected: _current.fontStyle == 3,
                      onSelected: (_) => _update(
                        _current.copyWith(fontStyle: 3),
                      ),
                    ),
                    ChoiceChip(
                      label: Text(_t('s_face_analog')),
                      selected: _current.fontStyle == 4,
                      onSelected: (_) => _update(
                        _current.copyWith(fontStyle: 4),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),

    ];
  }
}
