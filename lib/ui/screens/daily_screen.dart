import 'package:flutter/material.dart';

import '../../game/game_controller.dart';
import '../../game/level_config.dart';
import '../../game/progression.dart';
import '../../l10n/l10n.dart';
import '../../services/audio_service.dart';
import '../../services/storage.dart';
import '../theme.dart';
import '../widgets/block_tile.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/sub_page.dart';
import 'game_screen.dart';

Color difficultyColor(Difficulty d) => switch (d) {
      Difficulty.easy => AppColors.good,
      Difficulty.medium => const Color(0xFF6FC3FF),
      Difficulty.hard => const Color(0xFFFFB36B),
      Difficulty.expert => AppColors.danger,
    };

String difficultyLabel(Difficulty d) => tr(d.name);

/// Calendar of daily challenges. Any day — past, today or upcoming — can be
/// played; completed days get a star.
class DailyScreen extends StatefulWidget {
  const DailyScreen({super.key});

  @override
  State<DailyScreen> createState() => _DailyScreenState();
}

class _DailyScreenState extends State<DailyScreen> {
  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  final DateTime _today = _dateOnly(DateTime.now());
  late DateTime _month = DateTime(_today.year, _today.month);
  late DateTime _selected = _today;
  int _slideDir = 1;

  DateTime get _minMonth => DateTime(_today.year - 1, _today.month);
  DateTime get _maxMonth => DateTime(_today.year + 1, _today.month);

  void _shiftMonth(int delta) {
    final next = DateTime(_month.year, _month.month + delta);
    if (next.isBefore(_minMonth) || next.isAfter(_maxMonth)) return;
    AudioService.instance.play(Sfx.tap, volume: 0.5);
    setState(() {
      _slideDir = delta;
      _month = next;
    });
  }

  Future<void> _play() async {
    AudioService.instance.play(Sfx.whoosh, volume: 0.5);
    await Navigator.of(context).push(fadeRoute(GameScreen(controller: GameController.daily(_selected))));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final store = Storage.instance;
    return SubPage(
      title: tr('dailyChallenge'),
      trailing: StatPill(icon: Icons.star_rounded, label: '${store.dailyDone.length}'),
      children: [
        const SizedBox(height: 4),
        const _StreakCard(),
        const SizedBox(height: 14),
        _calendarCard(context, store),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.08), end: Offset.zero).animate(a),
              child: child,
            ),
          ),
          child: _ChallengeCard(
            key: ValueKey(_selected),
            date: _selected,
            isToday: _selected == _today,
            done: store.isDailyDone(_selected),
            onPlay: _play,
          ),
        ),
      ],
    );
  }

  Widget _calendarCard(BuildContext context, Storage store) {
    final loc = MaterialLocalizations.of(context);
    final firstDow = loc.firstDayOfWeekIndex; // 0 = Sunday
    final daysInMonth = DateUtils.getDaysInMonth(_month.year, _month.month);
    final leading = (DateTime(_month.year, _month.month).weekday % 7 - firstDow + 7) % 7;
    final cells = leading + daysInMonth;
    final rows = (cells / 7).ceil();

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => _shiftMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 30),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Text(
                    loc.formatMonthYear(_month),
                    key: ValueKey(_month),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 19, fontFamily: AppFonts.display, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              IconButton(
                onPressed: () => _shiftMonth(1),
                icon: const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 30),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Text(
                    loc.narrowWeekdays[(i + firstDow) % 7],
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (child, a) {
              final incoming = child.key == ValueKey(_month);
              final dx = (incoming ? 0.25 : -0.25) * _slideDir;
              return FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(begin: Offset(dx, 0), end: Offset.zero).animate(a),
                  child: child,
                ),
              );
            },
            child: Column(
              key: ValueKey(_month),
              children: [
                for (var r = 0; r < rows; r++)
                  Row(
                    children: [
                      for (var c = 0; c < 7; c++)
                        Expanded(child: _dayCell(r * 7 + c - leading + 1, daysInMonth, store)),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayCell(int day, int daysInMonth, Storage store) {
    if (day < 1 || day > daysInMonth) return const SizedBox(height: 46);
    final date = DateTime(_month.year, _month.month, day);
    final isToday = date == _today;
    final selected = date == _selected;
    final done = store.isDailyDone(date);
    final diff = LevelConfig.daily(date).difficulty!;
    final future = date.isAfter(_today);
    return GestureDetector(
      onTap: () {
        AudioService.instance.play(Sfx.tap, volume: 0.45);
        setState(() => _selected = date);
      },
      child: Padding(
        padding: const EdgeInsets.all(2.5),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          height: 41,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: selected
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFFD36B), Color(0xFFE59A1A)],
                  )
                : null,
            color: selected ? null : (done ? const Color(0x333DDC97) : const Color(0x33000000)),
            border: isToday && !selected ? Border.all(color: AppColors.accent, width: 2) : null,
            boxShadow: selected ? const [BoxShadow(color: Color(0x66FFC94A), blurRadius: 10)] : null,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Text(
                '$day',
                style: TextStyle(
                  color: selected ? Colors.white : (future ? Colors.white70 : Colors.white),
                  fontFamily: AppFonts.display, fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              Positioned(
                bottom: 4,
                child: done
                    ? Icon(Icons.star_rounded, size: 11, color: selected ? Colors.white : AppColors.accent)
                    : Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: difficultyColor(diff)),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({
    super.key,
    required this.date,
    required this.isToday,
    required this.done,
    required this.onPlay,
  });

  final DateTime date;
  final bool isToday;
  final bool done;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final cfg = LevelConfig.daily(date);
    final diff = cfg.difficulty!;
    final loc = MaterialLocalizations.of(context);
    return GlassCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isToday ? tr('today') : loc.formatMediumDate(date),
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontFamily: AppFonts.display, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _Chip(text: difficultyLabel(diff), color: difficultyColor(diff)),
                        if (done) _Chip(text: tr('completed'), color: AppColors.good, icon: Icons.check_rounded),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(tr('makeTile', {'tile': formatValue(cfg.goalExp)}),
                        style: const TextStyle(color: AppColors.textDim, fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Row(children: [
                      const Icon(Icons.monetization_on_rounded, color: AppColors.accent, size: 18),
                      Text(' +${cfg.coinsFor(3) ~/ (done ? 4 : 1)}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                      if (!done) ...[
                        const SizedBox(width: 10),
                        const Icon(Icons.card_giftcard_rounded, color: Color(0xFFFF7AD9), size: 18),
                        const Text(' +1', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                      ],
                    ]),
                  ],
                ),
              ),
              Pulse(amount: 0.05, child: TilePaint(exp: cfg.goalExp, size: 78, glow: true)),
            ],
          ),
          const SizedBox(height: 16),
          Shimmer(
            child: PuffyButton(
              width: double.infinity,
              height: 56,
              color: done ? const Color(0xFFB8763C) : AppColors.accent,
              shade: done ? const Color(0xFF6E3B18) : AppColors.accentDark,
              onTap: onPlay,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(done ? Icons.replay_rounded : Icons.play_arrow_rounded, size: 28),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text((done ? tr('playAgain') : tr('playChallenge')).toUpperCase(),
                        overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.color, this.icon});
  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withAlpha(50),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withAlpha(150)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) Icon(icon, size: 14, color: color),
            if (icon != null) const SizedBox(width: 3),
            Text(text, style: TextStyle(color: color, fontFamily: AppFonts.display, fontWeight: FontWeight.w700, fontSize: 12.5)),
          ],
        ),
      );
}

/// 7-day streak reward track (unlocks at level 10).
class _StreakCard extends StatelessWidget {
  const _StreakCard();

  @override
  Widget build(BuildContext context) {
    final s = Storage.instance;
    if (s.unlockedLevel < Milestones.streak) {
      return GlassCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(Icons.lock_rounded, color: AppColors.textDim),
            const SizedBox(width: 10),
            Expanded(
              child: Text(tr('streakLocked', {'n': Milestones.streak}),
                  style: const TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      );
    }
    final streak = s.streak;
    final doneToday = s.isDailyDone(DateTime.now());
    // Position in the 7-day cycle of the *next* reward to earn.
    final nextDay = streak % StreakRewards.coins.length + (doneToday ? 0 : 1);
    final current = doneToday ? (streak - 1) % 7 + 1 : nextDay;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        children: [
          Row(
            children: [
              const Text('🔥', style: TextStyle(fontSize: 24)),
              const SizedBox(width: 6),
              Text(tr('streakDays', {'n': streak}),
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontFamily: AppFonts.display, fontWeight: FontWeight.w700)),
              const Spacer(),
              Text(tr('streakRewards'),
                  style: const TextStyle(color: AppColors.textDim, fontWeight: FontWeight.w800, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var d = 1; d <= 7; d++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: _StreakDay(
                      day: d,
                      coins: StreakRewards.coins[d - 1],
                      bonus: StreakRewards.boosters[d - 1] > 0,
                      done: d < current || (doneToday && d == current),
                      next: !doneToday && d == current,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StreakDay extends StatelessWidget {
  const _StreakDay({required this.day, required this.coins, required this.bonus, required this.done, required this.next});
  final int day;
  final int coins;
  final bool bonus;
  final bool done;
  final bool next;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: done ? const Color(0x553DDC97) : (next ? const Color(0x44FFC94A) : const Color(0x33000000)),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: next ? AppColors.accent : (done ? AppColors.good : Colors.transparent), width: 1.5),
      ),
      child: Column(
        children: [
          Text(tr('dayN', {'n': day}),
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: const TextStyle(color: AppColors.textDim, fontSize: 9.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Icon(
            done ? Icons.check_circle_rounded : (bonus || day == 7 ? Icons.card_giftcard_rounded : Icons.monetization_on_rounded),
            size: 18,
            color: done ? AppColors.good : (day == 7 ? const Color(0xFFFF7AD9) : AppColors.accent),
          ),
          Text('$coins', style: const TextStyle(color: Colors.white, fontSize: 11, fontFamily: AppFonts.display, fontWeight: FontWeight.w700)),
        ],
      ),
    );
    return next ? Pulse(amount: 0.05, child: box) : box;
  }
}