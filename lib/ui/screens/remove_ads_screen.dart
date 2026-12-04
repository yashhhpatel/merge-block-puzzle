import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../services/billing_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/sub_page.dart';

/// Monthly "Remove Ads" subscription via Google Play Billing.
class RemoveAdsScreen extends StatefulWidget {
  const RemoveAdsScreen({super.key});

  @override
  State<RemoveAdsScreen> createState() => _RemoveAdsScreenState();
}

class _RemoveAdsScreenState extends State<RemoveAdsScreen> {
  final billing = BillingService.instance;

  @override
  void initState() {
    super.initState();
    billing.addListener(_onBilling);
    if (billing.product == null) billing.init();
  }

  @override
  void dispose() {
    billing.removeListener(_onBilling);
    super.dispose();
  }

  void _onBilling() {
    if (!mounted) return;
    if (billing.status == BillingStatus.error) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(tr('storeUnavailable')), behavior: SnackBarBehavior.floating));
      billing.clearStatus();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final subscribed = billing.subscribed;
    final buying = billing.status == BillingStatus.purchasing;
    return SubPage(
      title: tr('removeAds'),
      children: [
        const SizedBox(height: 8),
        SizedBox(
          height: 170,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const SunRays(size: 240, color: Color(0xFFFF7AD9)),
              Pulse(
                amount: 0.05,
                child: Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFF8FB1), Color(0xFFD9359F)],
                    ),
                    boxShadow: [BoxShadow(color: const Color(0xFFFF7AD9).withAlpha(140), blurRadius: 30)],
                  ),
                  child: Icon(subscribed ? Icons.verified_rounded : Icons.block_rounded,
                      color: Colors.white, size: 58),
                ),
              ),
            ],
          ),
        ),
        Text(
          tr('removeAdsHeadline'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 24, fontFamily: AppFonts.display, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 18),
        RowGroup(rows: [
          SettingRow(icon: Icons.view_day_rounded, color: const Color(0xFF6FA8FF), title: tr('noBanner'),
              trailing: const Icon(Icons.check_rounded, color: AppColors.good)),
          SettingRow(icon: Icons.fullscreen_rounded, color: const Color(0xFFE07A3C), title: tr('noInterstitial'),
              trailing: const Icon(Icons.check_rounded, color: AppColors.good)),
          SettingRow(icon: Icons.rocket_launch_rounded, color: const Color(0xFFFFB36B), title: tr('noAppOpen'),
              trailing: const Icon(Icons.check_rounded, color: AppColors.good)),
        ]),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(tr('rewardedNote'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textDim, fontSize: 13.5, height: 1.35)),
        ),
        const SizedBox(height: 22),
        if (subscribed)
          GlassCard(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                const Icon(Icons.favorite_rounded, color: AppColors.danger, size: 30),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(tr('adFreeActive'),
                      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          )
        else ...[
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(billing.price,
                    style: const TextStyle(color: Colors.white, fontSize: 40, fontFamily: AppFonts.display, fontWeight: FontWeight.w700)),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(tr('perMonth'),
                      style: const TextStyle(color: AppColors.textDim, fontSize: 17, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Shimmer(
            child: PuffyButton(
              width: double.infinity,
              height: 60,
              color: AppColors.good,
              shade: AppColors.goodDark,
              onTap: buying ? null : billing.buy,
              child: buying
                  ? const SizedBox(
                      width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
                  : Text(tr('subscribe').toUpperCase(), style: const TextStyle(fontSize: 21)),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text(tr('autoRenew'),
            textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textDim, fontSize: 12.5)),
      ],
    );
  }
}
