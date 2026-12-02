import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config.dart';
import '../../l10n/l10n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/sub_page.dart';

/// Contact Us: opens the mail app pre-addressed, or copies the address.
class ContactScreen extends StatelessWidget {
  const ContactScreen({super.key});

  void _toast(BuildContext context, String msg) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
  }

  Future<void> _copy(BuildContext context, {String? message}) async {
    await Clipboard.setData(const ClipboardData(text: AppConfig.supportEmail));
    if (context.mounted) _toast(context, message ?? tr('copied'));
  }

  Future<void> _email(BuildContext context) async {
    final uri = Uri(
      scheme: 'mailto',
      path: AppConfig.supportEmail,
      query: 'subject=${Uri.encodeComponent('${AppConfig.appName} ${AppConfig.version}')}',
    );
    var ok = false;
    try {
      ok = await launchUrl(uri);
    } catch (_) {}
    if (!ok && context.mounted) await _copy(context, message: tr('noEmailApp'));
  }

  @override
  Widget build(BuildContext context) {
    return SubPage(
      title: tr('contactUs'),
      children: [
        const SizedBox(height: 18),
        const Center(
          child: CircleAvatar(
            radius: 46,
            backgroundColor: Color(0x336FC3FF),
            child: Icon(Icons.mail_rounded, color: Color(0xFF6FC3FF), size: 50),
          ),
        ),
        const SizedBox(height: 20),
        GlassCard(
          child: Column(
            children: [
              Text(tr('contactIntro'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 16.5, height: 1.4, fontWeight: FontWeight.w600)),
              const SizedBox(height: 16),
              GestureDetector(
                onLongPress: () => _copy(context),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0x33000000),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.panelBorder),
                  ),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SelectableText(
                      AppConfig.supportEmail,
                      style: TextStyle(color: AppColors.accent, fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              PuffyButton(
                width: double.infinity,
                color: AppColors.good,
                shade: const Color(0xFF1E9E66),
                onTap: () => _email(context),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.send_rounded),
                    const SizedBox(width: 8),
                    Flexible(child: Text(tr('sendEmail'), overflow: TextOverflow.ellipsis)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              PuffyButton(
                width: double.infinity,
                height: 50,
                color: const Color(0xFF6B5BD6),
                shade: const Color(0xFF41349A),
                onTap: () => _copy(context),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.copy_rounded, size: 22),
                    const SizedBox(width: 8),
                    Flexible(
                        child: Text(tr('copyEmail'),
                            overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17))),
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
