import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../l10n/app_strings.dart';
import '../services/privacy_consent_service.dart';

enum LegalDocumentType { privacy, terms, disclaimer }

/// 应用内隐私政策 / 用户协议页。
///
/// 文案由 tool/legal/build_legal.py 统一生成到 assets/legal，避免网页和 App
/// 内文本不一致。简中、繁中、英文之外的语言回退英文。
class LegalDocumentPage extends StatelessWidget {
  final LegalDocumentType type;
  final bool showConsentAction;

  const LegalDocumentPage({
    super.key,
    required this.type,
    this.showConsentAction = false,
  });

  String get _docKey => switch (type) {
    LegalDocumentType.privacy => 'privacy',
    LegalDocumentType.terms => 'terms',
    LegalDocumentType.disclaimer => 'disclaimer',
  };

  String _languageKey(String code) {
    if (code == 'zh' || code == 'zh_hant') return code;
    return 'en';
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final languageCode = _languageKey(strings.code);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          switch (type) {
            LegalDocumentType.privacy => strings.t('s_privacy_policy'),
            LegalDocumentType.terms => strings.t('s_privacy_terms'),
            LegalDocumentType.disclaimer => strings.t('s_privacy_disclaimer'),
          },
        ),
      ),
      bottomNavigationBar: showConsentAction
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: () async {
                    await PrivacyConsentService.instance.accept();
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: Text(strings.t('s_privacy_agree')),
                ),
              ),
            )
          : null,
      body: FutureBuilder<Map<String, dynamic>>(
        future: _loadDocument(languageCode),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  languageCode == 'en'
                      ? 'Document could not be loaded.'
                      : '协议内容加载失败，请稍后重试。',
                ),
              ),
            );
          }

          final doc = snapshot.data!;
          final sections = (doc['sections'] as List? ?? const [])
              .whereType<Map>()
              .toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 40),
            children: [
              Text(
                doc['title']?.toString() ?? '',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                strings.t(
                  's_legal_updated',
                  <String, String>{'d': snapshot.data?['updated']?.toString() ?? ''},
                ),
                style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(context).hintColor,
                ),
              ),
              const SizedBox(height: 16),
              if ((doc['intro'] as String?)?.isNotEmpty == true)
                _IntroText(doc['intro'].toString()),
              ...sections.map(_buildSection),
            ],
          );
        },
      ),
    );
  }

  Future<Map<String, dynamic>> _loadDocument(String languageCode) async {
    final raw = await rootBundle.loadString(
      'assets/legal/legal_content.json',
    );
    final root = jsonDecode(raw) as Map<String, dynamic>;
    final updated = root['updated']?.toString() ?? '';
    final docs = root['docs'] as Map<String, dynamic>;
    final group = docs[_docKey] as Map<String, dynamic>;
    final selected =
        (group[languageCode] ?? group['en']) as Map<String, dynamic>;
    return <String, dynamic>{...selected, 'updated': updated};
  }

  Widget _buildSection(Map section) {
    final paragraphs = (section['p'] as List? ?? const [])
        .map((e) => e.toString())
        .where((e) => e.trim().isNotEmpty)
        .toList();
    final items = (section['items'] as List? ?? const [])
        .map((e) => e.toString())
        .where((e) => e.trim().isNotEmpty)
        .toList();
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            section['h']?.toString() ?? '',
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 7),
          ...paragraphs.map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Text(p, style: const TextStyle(fontSize: 13.5, height: 1.7)),
            ),
          ),
          if (items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: items
                    .map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 9, right: 8),
                              child: CircleAvatar(
                                radius: 2.2,
                                backgroundColor: Color(0xFF38BDF8),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                item,
                                style: const TextStyle(fontSize: 13.5, height: 1.7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
        ],
      ),
    );
  }
}

class _IntroText extends StatelessWidget {
  final String text;

  const _IntroText(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFF38BDF8).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF38BDF8).withValues(alpha: 0.28),
        ),
      ),
      child: Text(text, style: const TextStyle(fontSize: 13.2, height: 1.7)),
    );
  }
}
