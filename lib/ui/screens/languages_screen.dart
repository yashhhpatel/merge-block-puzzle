import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../services/audio_service.dart';
import '../theme.dart';
import '../widgets/sub_page.dart';

/// Pick one of the 15 supported languages; the whole app relabels live.
class LanguagesScreen extends StatelessWidget {
  const LanguagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: L10n.instance,
      builder: (context, _) {
        final current = L10n.instance.code;
        return SubPage(
          title: tr('language'),
          children: [
            const SizedBox(height: 6),
            RowGroup(rows: [
              for (final lang in L10n.languages)
                InkWell(
                  onTap: () {
                    AudioService.instance.play(Sfx.tap, volume: 0.6);
                    L10n.instance.select(lang.code);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    color: lang.code == current ? Colors.white.withAlpha(22) : Colors.transparent,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0x55000000),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(lang.code.toUpperCase(),
                              style: const TextStyle(
                                  color: Colors.white, fontFamily: AppFonts.display, fontWeight: FontWeight.w700, fontSize: 13)),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(lang.nativeName,
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w700)),
                              Text(lang.englishName,
                                  style: const TextStyle(color: AppColors.textDim, fontSize: 13)),
                            ],
                          ),
                        ),
                        AnimatedScale(
                          scale: lang.code == current ? 1 : 0,
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutBack,
                          child: const Icon(Icons.check_circle_rounded, color: AppColors.good, size: 26),
                        ),
                      ],
                    ),
                  ),
                ),
            ]),
          ],
        );
      },
    );
  }
}
