import 'package:in_app_review/in_app_review.dart';
import 'package:share_plus/share_plus.dart';

import '../config.dart';
import '../l10n/l10n.dart';
import 'storage.dart';

/// "Rate us" (Google Play in-app review) and "Share with friends".
class SocialService {
  SocialService._();

  static Future<void> rate() async {
    final review = InAppReview.instance;
    try {
      if (await review.isAvailable()) {
        await review.requestReview();
      } else {
        await review.openStoreListing();
      }
    } catch (_) {
      await review.openStoreListing();
    }
  }

  static Future<void> share() async {
    final text = tr('shareText', {
      'score': Storage.instance.bestScore,
      'url': AppConfig.playStoreUrl,
    });
    await SharePlus.instance.share(ShareParams(text: text, subject: AppConfig.appName));
  }
}
