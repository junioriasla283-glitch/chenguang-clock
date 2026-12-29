import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/privacy_consent_service.dart';
import 'legal_document_page.dart';

/// 首次启动隐私门：必须明确同意，或主动选择基础模式。
///
/// 不使用可误触关闭的普通弹窗，避免商店审核认为告知不充分；页面可滚动，
/// 小屏设备和大字号下按钮不会被裁切。
class PrivacyConsentPage extends StatelessWidget {
  const PrivacyConsentPage({super.key});

  Future<void> _openLegal(
    BuildContext context,
    LegalDocumentType type,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LegalDocumentPage(type: type),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final service = PrivacyConsentService.instance;
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF05070D),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: const LinearGradient(
                            colors: [Color(0xFF38BDF8), Color(0xFF818CF8)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF38BDF8)
                                  .withValues(alpha: 0.28),
                              blurRadius: 28,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.watch_later_rounded,
                          color: Colors.white,
                          size: 38,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      strings.t('s_privacy_gate_title'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      strings.t('s_privacy_gate_intro'),
                      style: const TextStyle(
                        color: Color(0xFFCBD5E1),
                        fontSize: 14,
                        height: 1.75,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _Point(
                      icon: Icons.storage_rounded,
                      text: strings.t('s_privacy_point_local'),
                    ),
                    _Point(
                      icon: Icons.location_on_outlined,
                      text: strings.t('s_privacy_point_location'),
                    ),
                    _Point(
                      icon: Icons.cloud_outlined,
                      text: strings.t('s_privacy_point_network'),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 14,
                      runSpacing: 8,
                      children: [
                        TextButton(
                          onPressed: () => _openLegal(
                            context,
                            LegalDocumentType.privacy,
                          ),
                          child: Text(strings.t('s_privacy_policy')),
                        ),
                        TextButton(
                          onPressed: () => _openLegal(
                            context,
                            LegalDocumentType.terms,
                          ),
                          child: Text(strings.t('s_privacy_terms')),
                        ),
                        TextButton(
                          onPressed: () => _openLegal(
                            context,
                            LegalDocumentType.disclaimer,
                          ),
                          child: Text(strings.t('s_privacy_disclaimer')),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF38BDF8),
                        foregroundColor: const Color(0xFF06121F),
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      onPressed: () => service.accept(),
                      child: Text(strings.t('s_privacy_agree')),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                        foregroundColor: const Color(0xFF94A3B8),
                      ),
                      onPressed: () => service.decline(),
                      child: Text(strings.t('s_privacy_decline_basic')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Point extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Point({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: const Color(0xFF7DD3FC)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Color(0xFFCBD5E1),
                fontSize: 13.2,
                height: 1.65,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 用户在基础模式下主动点天气/定位时，说明为什么不能刷新，并引导查看政策。
Future<bool?> showPrivacyRequiredDialog(BuildContext context) {
  final strings = AppStrings.of(context);
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(strings.t('s_privacy_required_title')),
      content: SingleChildScrollView(
        child: Text(
          strings.t('s_privacy_required_body'),
          style: const TextStyle(height: 1.6),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(strings.t('s_privacy_basic_continue')),
        ),
        FilledButton(
          onPressed: () async {
            Navigator.of(dialogContext).pop(true);
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const LegalDocumentPage(
                  type: LegalDocumentType.privacy,
                  showConsentAction: true,
                ),
              ),
            );
          },
          child: Text(strings.t('s_privacy_review_agree')),
        ),
      ],
    ),
  );
}
