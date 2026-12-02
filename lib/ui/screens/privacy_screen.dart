import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config.dart';
import '../../l10n/l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/sub_page.dart';

/// Privacy Policy page. Opens the hosted policy once
/// [AppConfig.privacyPolicyUrl] is filled in; until then it shows a
/// "coming soon" note.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  bool get _hasUrl => AppConfig.privacyPolicyUrl.isNotEmpty;

  Future<void> _open() async {
    final uri = Uri.parse(AppConfig.privacyPolicyUrl);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return SubPage(
      title: tr('privacyPolicy'),
      children: [
        const SizedBox(height: 18),
        const Center(
          child: CircleAvatar(
            radius: 46,
            backgroundColor: Color(0x338BE38B),
            child: Icon(Icons.shield_rounded, color: Color(0xFF8BE38B), size: 52),
          ),
        ),
        const SizedBox(height: 20),
        GlassCard(
          child: Column(
            children: [
              Text(tr('privacyIntro'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 16.5, height: 1.4, fontWeight: FontWeight.w600)),
              if (!_hasUrl) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0x22FFC94A),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0x55FFC94A)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.schedule_rounded, color: AppColors.accent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(tr('privacySoon'),
                            style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              PuffyButton(
                width: double.infinity,
                color: const Color(0xFF6FA8FF),
                shade: const Color(0xFF3A6FD0),
                onTap: _hasUrl ? _open : null,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.open_in_new_rounded),
                    const SizedBox(width: 8),
                    Flexible(child: Text(tr('openPolicy'), overflow: TextOverflow.ellipsis)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
