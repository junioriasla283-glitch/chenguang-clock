part of 'settings_screen.dart';

/// 设置页「_settingsHead」板块的界面代码（拆分自原 build() 的连续片段）。

extension _SettingsSectionHead on _SettingsScreenState {
  /// 顶部：语言、诊断入口、分类宫格/主从布局
  List<Widget> _settingsHead({
    required AppStrings strings,
    required bool isDark,
    required Color cardBg,
    required Color fgColor,
    required Color subFgColor,
    required Color dividerColor,
    // 宽屏主从布局下，手势指南已移到顶部轮播条，内容区不再重复展示。
    bool showGestureGuide = true,
  }) {
    return <Widget>[
      if (_isSectionVisible('general')) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 8, 8),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0xFF64748B).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: const Color(0xFF64748B).withValues(alpha: 0.25),
                    width: 0.7,
                  ),
                ),
                child: const Icon(
                  Icons.settings_rounded,
                  size: 16,
                  color: Color(0xFF64748B),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  strings.sectionTitle('general'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                    color: fgColor,
                  ),
                ),
              ),
            ],
          ),
        ),
        // 作者声明卡片：默认仅一行标题，点击展开全文与二维码。
        _card(
          bg: cardBg,
          borderColor: const Color(0xFF38BDF8).withValues(alpha: 0.35),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _rebuild(
                  () => _authorExpanded = !_authorExpanded,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.verified_user_rounded,
                        size: 16,
                        color: Color(0xFF38BDF8),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          strings.aboutTitle,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: fgColor,
                          ),
                        ),
                      ),
                      AnimatedRotation(
                        turns: _authorExpanded ? 0.5 : 0,
                        duration: const Duration(
                          milliseconds: 220,
                        ),
                        curve: Curves.easeOutCubic,
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: subFgColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: _authorExpanded
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(
                          14,
                          0,
                          14,
                          14,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // 作者身份行：微信头像 + 软件名 + 一句身份说明。
                                  Row(
                                    children: [
                                      ClipOval(
                                        child: Image.asset(
                                          'assets/images/author_avatar.jpg',
                                          width: 44,
                                          height: 44,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              strings.t('app_name'),
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: fgColor,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              _t('s_author_role'),
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                height: 1.3,
                                                color: subFgColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    _t('s_author_body'),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      height: 1.45,
                                      color: subFgColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            GestureDetector(
                              onTap: () {
                                showDialog<void>(
                                  context: context,
                                  builder: (ctx) => Dialog(
                                    backgroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        16,
                                      ),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(
                                        16,
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            child: Image.asset(
                                              'assets/images/author_qr.png',
                                              width: 240,
                                              height: 240,
                                              fit: BoxFit.contain,
                                            ),
                                          ),
                                          const SizedBox(
                                            height: 8,
                                          ),
                                          Text(
                                            _t('s_wechat_id'),
                                            style: TextStyle(
                                              color: Colors.black87,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.all(
                                  4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(
                                    10,
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    6,
                                  ),
                                  child: Image.asset(
                                    'assets/images/author_qr.png',
                                    width: 76,
                                    height: 76,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // 功能简介独立成卡：不再折叠在作者声明里，方便用户和审核快速了解功能。
        _card(
          bg: cardBg,
          borderColor: dividerColor,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _rebuild(
                  () => _introExpanded = !_introExpanded,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: Color(0xFF38BDF8),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _t('s_intro_title'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: fgColor,
                          ),
                        ),
                      ),
                      AnimatedRotation(
                        turns: _introExpanded ? 0.5 : 0,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: subFgColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: _introExpanded
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                        child: Text(
                          _t('app_intro_desc'),
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: subFgColor.withValues(alpha: 0.9),
                          ),
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
        if (showGestureGuide) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(
                  14,
                  12,
                  14,
                  12,
                ),
                decoration: BoxDecoration(
                  color: cardBg.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: dividerColor,
                    width: 0.9,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        AppGlassIcon(
                          kind: AppGlassIconKind.gesture,
                          size: 28,
                          isDark: isDark,
                          withBadge: true,
                        ),
                        const SizedBox(width: 9),
                        Text(
                          _t('gesture_guide_title'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: fgColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _t('gesture_guide_body'),
                      style: TextStyle(
                        fontSize: 12.2,
                        height: 1.55,
                        color: subFgColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],

        const SizedBox(height: 10),
        _card(
          bg: cardBg,
          borderColor: dividerColor,
          radius: 12,
          borderWidth: 1,
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            leading: _buildSubIcon(
              Icons.translate_rounded,
              const Color(0xFF6366F1),
            ),
            title: Text(
              strings.t('lang_title'),
              key: _anchorKey('lang'),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: _sub(
              strings.t('lang_sub', <String, String>{
                'n': AppStrings.nativeNames[_current.languageCode] ?? '',
              }),
              style: TextStyle(
                fontSize: 12.5,
                color: subFgColor,
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: _pickLanguage,
          ),
        ),

        if (UpdateChannel.isOfficial) ...[
          const SizedBox(height: 10),
          AppUpdateSection(
            cardBg: cardBg,
            fgColor: fgColor,
            subFgColor: subFgColor,
            dividerColor: dividerColor,
          ),
        ],

        const SizedBox(height: 10),
        // 排障入口：本行只把本地日志导出分享，由你选接收方。
        _card(
          bg: cardBg,
          borderColor: dividerColor,
          radius: 12,
          borderWidth: 1,
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            leading: _buildSubIcon(
              Icons.bug_report_rounded,
              const Color(0xFF94A3B8),
            ),
            title: Text(
              strings.t('s_diag_title'),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: _sub(
              strings.t('s_diag_sub'),
              style: TextStyle(
                fontSize: 12.5,
                color: subFgColor,
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: _exportDiagnostics,
          ),
        ),

        const SizedBox(height: 10),
        // 手动上传：点一下把诊断文本直接传到开发者日志桶，不用自己发文件。
        _card(
          bg: cardBg,
          borderColor: dividerColor,
          radius: 12,
          borderWidth: 1,
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            leading: _buildSubIcon(
              Icons.cloud_upload_rounded,
              const Color(0xFF42A5F5),
            ),
            title: Text(
              strings.t('s_upload_title'),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: _sub(
              strings.t('s_upload_sub'),
              style: TextStyle(
                fontSize: 12.5,
                color: subFgColor,
              ),
            ),
            trailing: _uploading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.chevron_right),
            enabled: !_uploading,
            onTap: _uploadDiagnostics,
          ),
        ),

        const SizedBox(height: 10),
        _buildLegalCard(
          strings: strings,
          cardBg: cardBg,
          fgColor: fgColor,
          subFgColor: subFgColor,
          dividerColor: dividerColor,
        ),

        const SizedBox(height: 10),
        _buildReleaseInfoCard(
          strings: strings,
          cardBg: cardBg,
          fgColor: fgColor,
          subFgColor: subFgColor,
          dividerColor: dividerColor,
        ),
      ],
      if (!_wideLayout && _mobileHome) ...[
        _buildCategoryGrid(
          cardBg: cardBg,
          dividerColor: dividerColor,
          fgColor: fgColor,
          subFgColor: subFgColor,
        ),
        const SizedBox(height: 12),
      ],
    ];
  }

  /// 隐私政策、用户协议与同意状态管理。
  Widget _buildLegalCard({
    required AppStrings strings,
    required Color cardBg,
    required Color fgColor,
    required Color subFgColor,
    required Color dividerColor,
  }) {
    final consent = PrivacyConsentService.instance;
    return _card(
      bg: cardBg,
      borderColor: dividerColor,
      radius: 12,
      borderWidth: 1,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            leading: _buildSubIcon(
              Icons.privacy_tip_outlined,
              const Color(0xFF14B8A6),
            ),
            title: Text(
              strings.t('s_privacy_policy'),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const LegalDocumentPage(
                    type: LegalDocumentType.privacy,
                  ),
                ),
              );
            },
          ),
          Divider(height: 1, color: dividerColor),
          ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            leading: _buildSubIcon(
              Icons.description_outlined,
              const Color(0xFF6366F1),
            ),
            title: Text(
              strings.t('s_privacy_terms'),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const LegalDocumentPage(
                    type: LegalDocumentType.terms,
                  ),
                ),
              );
            },
          ),
          Divider(height: 1, color: dividerColor),
          ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            leading: _buildSubIcon(
              consent.accepted
                  ? Icons.verified_user_outlined
                  : Icons.lock_outline_rounded,
              consent.accepted
                  ? const Color(0xFF22C55E)
                  : const Color(0xFFF59E0B),
            ),
            title: Text(
              consent.accepted
                  ? strings.t('s_privacy_withdraw')
                  : strings.t('s_privacy_review_agree'),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              consent.accepted
                  ? strings.t('s_privacy_point_network')
                  : strings.t('s_privacy_required_body'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: subFgColor),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              if (consent.accepted) {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: Text(strings.t('s_privacy_withdraw')),
                    content: Text(strings.t('s_privacy_withdraw_body')),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                        child: Text(strings.t('s_cancel')),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                        child: Text(strings.t('s_ok')),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) {
                  await PrivacyConsentService.instance.reset();
                }
              } else {
                if (!mounted) return;
                await showPrivacyRequiredDialog(context);
              }
            },
          ),
        ],
      ),
    );
  }

  /// 应用信息与合规卡：版本、天气来源、免责声明；
  /// 反馈邮箱与备案号在 [ReleaseInfo] 配置后才显示。
  Widget _buildReleaseInfoCard({
    required AppStrings strings,
    required Color cardBg,
    required Color fgColor,
    required Color subFgColor,
    required Color dividerColor,
  }) {
    const email = ReleaseInfo.feedbackEmail;
    const icp = ReleaseInfo.icpRecordNumber;
    return _card(
      bg: cardBg,
      borderColor: dividerColor,
      radius: 12,
      borderWidth: 1,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _buildSubIcon(
                  Icons.info_outline_rounded,
                  const Color(0xFF0EA5E9),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    strings.t('s_about_card_title'),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: fgColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _releaseInfoRow(
              strings.t('s_about_version_label'),
              AppLog.appVersion,
              fgColor,
              subFgColor,
            ),
            // 应用内更新只在自分发渠道显示；商店包走商店更新，避免审核风险。
            // 「检查更新」卡已统一放到“界面语言”之后，这里不再重复。
            _releaseInfoRow(
              strings.t('s_about_weather_source'),
              strings.t('s_about_weather_source_value'),
              fgColor,
              subFgColor,
            ),
            if (icp.isNotEmpty)
              _releaseInfoRow(
                strings.t('s_about_icp'),
                icp,
                fgColor,
                subFgColor,
              ),
            const SizedBox(height: 6),
            Text(
              strings.t('s_about_disclaimer'),
              style: TextStyle(
                fontSize: 11.5,
                height: 1.5,
                color: subFgColor.withValues(alpha: 0.92),
              ),
            ),
            if (email.isNotEmpty) ...[
              Divider(height: 20, color: dividerColor),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _openFeedbackMail(email, strings),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Icon(
                        Icons.mail_outline_rounded,
                        size: 15,
                        color: subFgColor,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        strings.t('s_about_feedback'),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: subFgColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          email,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: fgColor,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.arrow_outward_rounded,
                        size: 14,
                        color: subFgColor,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 点反馈邮箱：优先拉起系统邮件 App 并填好收件人与主题；
  /// 设备没装邮件客户端（或平板没配邮箱）时退回“复制地址”，
  /// 保证任何情况下用户都能把意见发出来。
  Future<void> _openFeedbackMail(String email, AppStrings strings) async {
    final Uri mailto = Uri(
      scheme: 'mailto',
      path: email,
      query:
          'subject=${Uri.encodeComponent(strings.t('s_about_email_subject'))}',
    );
    bool launched = false;
    try {
      launched = await launchUrl(mailto, mode: LaunchMode.externalApplication);
    } catch (e) {
      AppLog.instance.warn('about', '拉起邮件 App 失败，改为复制地址', e);
    }
    if (!mounted) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    if (launched) return;
    await Clipboard.setData(ClipboardData(text: email));
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(strings.t('s_about_email_copied')),
        duration: const Duration(milliseconds: 1600),
      ),
    );
  }

  Widget _releaseInfoRow(
    String label,
    String value,
    Color fgColor,
    Color subFgColor,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: TextStyle(fontSize: 12.2, color: subFgColor),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.2,
                height: 1.4,
                fontWeight: FontWeight.w600,
                color: fgColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
