import 'package:flutter/material.dart';

import '../../game/game_controller.dart';
import '../../game/level_config.dart';
import '../../l10n/l10n.dart';
import '../../services/audio_service.dart';
import '../../services/storage.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/sub_page.dart';
import 'game_screen.dart';

/// Endless and Time Attack (unlocked at level 200).
class ModesScreen extends StatefulWidget {
  const ModesScreen({super.key});

  @override
  State<ModesScreen> createState() => _ModesScreenState();
}

class _ModesScreenState extends State<ModesScreen> {
  bool get _unlocked => Storage.instance.unlockedLevel >= Milestones.modes;

  Future<void> _play(GameController c) async {
    AudioService.instance.play(Sfx.whoosh, volume: 0.5);
    await Navigator.of(context).push(fadeRoute(GameScreen(controller: c)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = Storage.instance;
    return SubPage(
      title: tr('modes'),
      children: [
        if (!_unlocked)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: GlassCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.lock_rounded, color: AppColors.accent, size: 30),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('unlockAt', {'n': Milestones.modes}),
                            style: const TextStyle(color: Colors.white, fontSize: 17, fontFamily: AppFonts.display, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: (s.unlockedLevel / Milestones.modes).clamp(0.0, 1.0),
                            minHeight: 8,
                            backgroundColor: Colors.white12,
                            color: AppColors.accent,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text('${tr('level')} ${s.unlockedLevel} / ${Milestones.modes}',
                            style: const TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        _ModeCard(
          icon: Icons.all_inclusive_rounded,
          colors: const [Color(0xFF6FC3FF), Color(0xFF2A84E0)],
          title: tr('endless'),
          body: tr('endless_d'),
          best: s.stat('bestEndless'),
          locked: !_unlocked,
          onPlay: () => _play(GameController.endless()),
        ),
        const SizedBox(height: 14),
        _ModeCard(
          icon: Icons.timer_rounded,
          colors: const [Color(0xFFFF9EC7), Color(0xFFD9359F)],
          title: tr('timeAttack'),
          body: tr('timeAttack_d'),
          best: s.stat('bestTimeAttack'),
          locked: !_unlocked,
          onPlay: () => _play(GameController.timeAttack()),
        ),
      ],
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.icon,
    required this.colors,
    required this.title,
    required this.body,
    required this.best,
    required this.locked,
    required this.onPlay,
  });

  final IconData icon;
  final List<Color> colors;
  final String title;
  final String body;
  final int best;
  final bool locked;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: locked ? 0.55 : 1,
      child: GlassCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(colors: colors),
                    boxShadow: [BoxShadow(color: colors.first.withAlpha(120), blurRadius: 16)],
                  ),
                  child: Icon(locked ? Icons.lock_rounded : icon, color: Colors.white, size: 36),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(color: Colors.white, fontSize: 21, fontFamily: AppFonts.display, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(body,
                          style: const TextStyle(
                              color: AppColors.textDim, fontSize: 14, height: 1.3, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(Icons.emoji_events_rounded, color: AppColors.accent, size: 20),
                const SizedBox(width: 6),
                Text('${tr('best')}: ${formatScore(best)}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                const Spacer(),
                PuffyButton(
                  width: 130,
                  height: 46,
                  color: colors.first,
                  shade: colors.last,
                  onTap: locked ? null : onPlay,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.play_arrow_rounded, size: 26),
                      Flexible(child: Text(tr('play').toUpperCase(), overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
