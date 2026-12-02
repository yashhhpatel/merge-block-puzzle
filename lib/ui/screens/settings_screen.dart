import 'package:flutter/material.dart';

import '../../config.dart';
import '../../l10n/l10n.dart';
import '../../services/ads_service.dart';
import '../../services/audio_service.dart';
import '../../services/billing_service.dart';
import '../../services/storage.dart';
import '../theme.dart';
import '../widgets/fx.dart';
import '../widgets/sub_page.dart';
import '../../game/cosmetics.dart';
import '../../services/notification_service.dart';
import '../../services/social_service.dart';
import 'contact_screen.dart';
import 'languages_screen.dart';
import 'onboarding_screen.dart';
import 'privacy_screen.dart';
import 'remove_ads_screen.dart';
import 'shop_screen.dart';

/// Single home for every option: audio, language, purchases and support.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final s = Storage.instance;

  Future<void> _go(Widget page) async {
    AudioService.instance.play(Sfx.tap, volume: 0.5);
    await Navigator.of(context).push(slideRoute(page));
    if (mounted) setState(() {});
  }

  Future<void> _restore() async {
    final billing = BillingService.instance;
    await billing.restore();
    if (!mounted) return;
    final msg = switch (billing.status) {
      BillingStatus.restored => tr('restored'),
      BillingStatus.nothingToRestore => tr('nothingToRestore'),
      _ => tr('storeUnavailable'),
    };
    billing.clearStatus();
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
    setState(() {});
  }

  Future<void> _toggleReminder(bool on) async {
    if (on) {
      final ok = await NotificationService.instance.enable();
      if (!ok && mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(SnackBar(content: Text(tr('notifDenied')), behavior: SnackBarBehavior.floating));
      }
    } else {
      await NotificationService.instance.disable();
    }
    if (mounted) setState(() {});
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute),
    );
    if (picked == null) return;
    await NotificationService.instance.setTime(picked.hour, picked.minute);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final adFree = AdsService.instance.adFree;
    return SubPage(
      title: tr('settings'),
      children: [
        SectionLabel(tr('audio')),
        RowGroup(rows: [
          SettingRow(
            icon: Icons.music_note_rounded,
            color: const Color(0xFFFF7AD9),
            title: tr('music'),
            trailing: GameSwitch(
              value: s.music,
              onChanged: (v) async {
                await AudioService.instance.setMusic(v);
                setState(() {});
              },
            ),
          ),
          SettingRow(
            icon: Icons.volume_up_rounded,
            color: const Color(0xFF6FA8FF),
            title: tr('sound'),
            trailing: GameSwitch(
              value: s.sound,
              onChanged: (v) {
                setState(() => s.sound = v);
                AudioService.instance.play(Sfx.tap);
              },
            ),
          ),
          SettingRow(
            icon: Icons.vibration_rounded,
            color: const Color(0xFF3DDC97),
            title: tr('haptics'),
            trailing: GameSwitch(
              value: s.haptics,
              onChanged: (v) {
                setState(() => s.haptics = v);
                AudioService.instance.haptic();
              },
            ),
          ),
        ]),
        SectionLabel(tr('general')),
        RowGroup(rows: [
          SettingRow(
            icon: Icons.translate_rounded,
            color: const Color(0xFFB07CFF),
            title: tr('language'),
            value: L10n.instance.current.nativeName,
            onTap: () => _go(const LanguagesScreen()),
          ),
          SettingRow(
            icon: Icons.help_rounded,
            color: const Color(0xFFFFB36B),
            title: tr('howToPlay'),
            onTap: () => _go(const OnboardingScreen(replay: true)),
          ),
          SettingRow(
            icon: Icons.palette_rounded,
            color: const Color(0xFFFF7AD9),
            title: tr('skinsThemes'),
            value: tr(Cosmetics.instance.skin.nameKey),
            onTap: () => _go(const ShopScreen()),
          ),
        ]),
        SectionLabel(tr('notifications')),
        RowGroup(rows: [
          SettingRow(
            icon: Icons.notifications_active_rounded,
            color: const Color(0xFFFFC94A),
            title: tr('dailyReminder'),
            trailing: GameSwitch(value: s.reminderOn, onChanged: _toggleReminder),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            child: s.reminderOn
                ? SettingRow(
                    icon: Icons.schedule_rounded,
                    color: const Color(0xFF6FA8FF),
                    title: tr('reminderTime'),
                    value: TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute).format(context),
                    onTap: _pickTime,
                  )
                : const SizedBox(width: double.infinity),
          ),
        ]),
        SectionLabel(tr('purchases')),
        RowGroup(rows: [
          SettingRow(
            icon: Icons.block_rounded,
            color: AppColors.danger,
            title: tr('removeAds'),
            trailing: adFree ? _ActiveBadge(text: tr('active')) : null,
            onTap: () => _go(const RemoveAdsScreen()),
          ),
          SettingRow(
            icon: Icons.restore_rounded,
            color: const Color(0xFF5FE0D0),
            title: tr('restorePurchases'),
            onTap: _restore,
          ),
        ]),
        SectionLabel(tr('support')),
        RowGroup(rows: [
          SettingRow(
            icon: Icons.star_rounded,
            color: AppColors.accent,
            title: tr('rateUs'),
            onTap: SocialService.rate,
          ),
          SettingRow(
            icon: Icons.share_rounded,
            color: const Color(0xFF3DDC97),
            title: tr('shareFriends'),
            onTap: SocialService.share,
          ),
          SettingRow(
            icon: Icons.mail_rounded,
            color: const Color(0xFF6FC3FF),
            title: tr('contactUs'),
            onTap: () => _go(const ContactScreen()),
          ),
          SettingRow(
            icon: Icons.shield_rounded,
            color: const Color(0xFF8BE38B),
            title: tr('privacyPolicy'),
            onTap: () => _go(const PrivacyScreen()),
          ),
        ]),
        const SizedBox(height: 22),
        Center(
          child: Text('${AppConfig.appName} • ${tr('version')} ${AppConfig.version}',
              style: const TextStyle(color: AppColors.textDim, fontSize: 13, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}

class _ActiveBadge extends StatelessWidget {
  const _ActiveBadge({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: AppColors.good, borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
      );
}
