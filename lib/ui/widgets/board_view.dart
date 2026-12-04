import 'package:flutter/material.dart';

import '../../game/game_controller.dart';
import '../../game/models.dart';
import '../../services/audio_service.dart';
import '../theme.dart';
import 'block_tile.dart';
import 'fx.dart';
import 'wood.dart';

/// Interactive board. Drag the top block of a column onto another column,
/// or tap a column to pick its top block and tap a destination.
class BoardView extends StatefulWidget {
  const BoardView({super.key, required this.game});
  final GameController game;

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> {
  int? _fromCol;
  int? _dragId;
  Offset? _dragPos; // centre of the dragged tile, board-local
  bool _dragging = false;

  GameController get g => widget.game;

  void _clearSelection() {
    _fromCol = null;
    _dragId = null;
    _dragPos = null;
    _dragging = false;
  }

  int _colAt(double x, double cell) => (x / cell).floor().clamp(0, g.board.cols - 1);

  void _commit(int to) {
    final from = _fromCol;
    setState(_clearSelection);
    if (from != null && g.canMove(from, to)) g.move(from, to);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final b = g.board;
      final cell = (box.maxWidth / b.cols).clamp(0.0, box.maxHeight / b.rows);
      final w = cell * b.cols, h = cell * b.rows;
      final gap = cell * 0.06;
      final tile = cell - gap * 2;

      Offset cellOrigin(num c, num r) => Offset(c * cell + gap, (b.rows - 1 - r) * cell + gap);

      final target = _dragging && _dragPos != null ? _colAt(_dragPos!.dx, cell) : null;
      final riseSoon = g.movesUntilRise == 1;

      return Center(
        child: SizedBox(
          width: w,
          height: h,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => _onTap(d.localPosition, cell),
            onPanStart: (d) => _onPanStart(d.localPosition, cell),
            onPanUpdate: (d) {
              if (!_dragging) return;
              setState(() => _dragPos = _dragPos! + d.delta);
            },
            onPanEnd: (_) {
              if (!_dragging || _dragPos == null) return;
              _commit(_colAt(_dragPos!.dx, cell));
            },
            onPanCancel: () => setState(_clearSelection),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Empty cell slots.
                for (var c = 0; c < b.cols; c++)
                  for (var r = 0; r < b.rows; r++)
                    Positioned(
                      left: cellOrigin(c, r).dx,
                      top: cellOrigin(c, r).dy,
                      width: tile,
                      height: tile,
                      child: InsetCell(size: tile),

                    ),
                // Danger glow on columns that would overflow on the next rise.
                for (var c = 0; c < b.cols; c++)
                  if (b.height(c) >= b.rows - (riseSoon ? 1 : 0))
                    Positioned(
                      left: c * cell + gap / 2,
                      top: 0,
                      width: cell - gap,
                      height: cell * 1.4,
                      child: const IgnorePointer(child: _DangerGlow()),
                    ),
                // Drop target / selection highlight.
                for (final c in [?target, if (!_dragging) ?_fromCol])
                  Positioned(
                    left: c * cell + gap / 2,
                    top: 0,
                    width: cell - gap,
                    height: h,
                    child: IgnorePointer(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 120),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(tile * 0.25),
                          color: (c == _fromCol && !_dragging) || g.canMove(_fromCol ?? -1, c)
                              ? Colors.white.withAlpha(30)
                              : AppColors.danger.withAlpha(40),
                          border: Border.all(color: Colors.white.withAlpha(60), width: 1.5),
                        ),
                      ),
                    ),
                  ),
                // Landing preview for drags.
                if (target != null && _fromCol != null && g.canMove(_fromCol!, target))
                  Positioned(
                    left: cellOrigin(target, b.height(target)).dx,
                    top: cellOrigin(target, b.height(target)).dy,
                    width: tile,
                    height: tile,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(tile * 0.2),
                          border: Border.all(color: Colors.white.withAlpha(150), width: 2),
                        ),
                      ),
                    ),
                  ),
                // Blocks.
                for (final cellInfo in b.cells) _buildTile(cellInfo, cellOrigin, tile),
                // Hint: ring on the block to move + glowing landing slot.
                if (g.hint case final h? when b.height(h.from) > 0 && !b.isFull(h.to)) ...[
                  Positioned(
                    key: ValueKey('hintFrom${h.from}'),
                    left: cellOrigin(h.from, b.height(h.from) - 1).dx - tile * 0.08,
                    top: cellOrigin(h.from, b.height(h.from) - 1).dy - tile * 0.08,
                    width: tile * 1.16,
                    height: tile * 1.16,
                    child: const IgnorePointer(child: _HintRing()),
                  ),
                  Positioned(
                    key: ValueKey('hintTo${h.to}'),
                    left: cellOrigin(h.to, b.height(h.to)).dx,
                    top: cellOrigin(h.to, b.height(h.to)).dy,
                    width: tile,
                    height: tile,
                    child: IgnorePointer(child: _HintTarget(size: tile, pointLeft: h.to < h.from)),
                  ),
                ],                // Merge ghosts flying into survivors.
                for (final gh in g.ghosts)
                  _Ghost(
                    key: ValueKey('gh${gh.key}'),
                    ghost: gh,
                    from: cellOrigin(gh.fromC, gh.fromR),
                    to: cellOrigin(gh.toC, gh.toR),
                    size: tile,
                  ),
                // Spark bursts where blocks merged or were smashed.
                for (final gh in {for (final gh in g.ghosts) '${gh.toC}:${gh.toR}': gh}.values)
                  Positioned(
                    key: ValueKey('burst${gh.key}'),
                    left: cellOrigin(gh.toC, gh.toR).dx - tile * 0.6,
                    top: cellOrigin(gh.toC, gh.toR).dy - tile * 0.6,
                    width: tile * 2.2,
                    height: tile * 2.2,
                    child: ParticleBurst(
                      color: gh.blast ? const Color(0xFFFF9F43) : tileColors(gh.exp + 1).$1,
                      size: tile * 2.2,
                      seed: gh.key,
                      count: gh.blast ? 18 : 12,
                    ),
                  ),
                // Score and combo popups.
                for (final t in g.texts)
                  _FloatText(
                    key: ValueKey('tx${t.key}'),
                    text: t,
                    origin: cellOrigin(t.c, t.r) + Offset(tile / 2, 0),
                    cell: cell,
                    width: w,
                  ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildTile(({Tile tile, int c, int r}) info, Offset Function(num, num) origin, double size) {
    final t = info.tile;
    final isDragged = _dragging && t.id == _dragId;
    final isSelected = (!_dragging && t.id == _dragId) || (g.swapMode && t.id == g.swapFirstId);
    var pos = origin(info.c, info.r);
    if (isDragged) pos = _dragPos! - Offset(size / 2, size / 2);
    if (isSelected) pos = pos.translate(0, -size * 0.12);
    return AnimatedPositioned(
      key: ValueKey(t.id),
      duration: isDragged ? Duration.zero : const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      left: pos.dx,
      top: pos.dy,
      width: size,
      height: size,
      child: BlockTile(
        tile: t,
        size: size,
        lifted: isDragged || isSelected,
      ),
    );
  }

  /// Frozen, locked and boss blocks can't be picked up: buzz instead.
  bool _pickable(int c) {
    final b = g.board;
    if (b.height(c) == 0) return false;
    if (b.columns[c].last.movable) return true;
    AudioService.instance.play(Sfx.tap, volume: 0.4);
    AudioService.instance.haptic();
    return false;
  }

  ({int c, int r})? _cellAt(Offset p, double cell) {
    final c = (p.dx / cell).floor();
    final r = g.board.rows - 1 - (p.dy / cell).floor();
    if (c < 0 || c >= g.board.cols || r < 0 || r >= g.board.rows) return null;
    return (c: c, r: r);
  }

  void _onTap(Offset p, double cell) {
    if (g.busy) return;
    if (g.hammerMode) {
      final hit = _cellAt(p, cell);
      if (hit != null && g.board.at(hit.c, hit.r) != null) g.smash(hit.c, hit.r);
      return;
    }
    if (g.swapMode) {
      final hit = _cellAt(p, cell);
      if (hit != null) g.swapTap(hit.c, hit.r);
      return;
    }
    final c = _colAt(p.dx, cell);
    if (_fromCol == null) {
      if (!_pickable(c)) return;
      AudioService.instance.play(Sfx.pick, volume: 0.5);
      setState(() {
        _fromCol = c;
        _dragId = g.board.columns[c].last.id;
      });
    } else if (_fromCol == c) {
      setState(_clearSelection);
    } else {
      _commit(c);
    }
  }

  void _onPanStart(Offset p, double cell) {
    if (g.busy || g.hammerMode || g.swapMode) return;
    final c = _colAt(p.dx, cell);
    if (!_pickable(c)) {
      setState(_clearSelection);
      return;
    }
    final b = g.board;
    final top = b.columns[c].last;
    final r = b.height(c) - 1;
    AudioService.instance.play(Sfx.pick, volume: 0.5);
    setState(() {
      _fromCol = c;
      _dragId = top.id;
      _dragging = true;
      // Start from the block's own centre so it doesn't jump to the finger.
      _dragPos = Offset(c * cell + cell / 2, (b.rows - 1 - r) * cell + cell / 2);
    });
  }
}

class _DangerGlow extends StatefulWidget {
  const _DangerGlow();
  @override
  State<_DangerGlow> createState() => _DangerGlowState();
}

class _DangerGlowState extends State<_DangerGlow> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.35, end: 0.9).animate(_c),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.danger.withAlpha(170), AppColors.danger.withAlpha(0)],
          ),
        ),
      ),
    );
  }
}

class _Ghost extends StatelessWidget {
  const _Ghost({super.key, required this.ghost, required this.from, required this.to, required this.size});
  final MergeGhost ghost;
  final Offset from, to;
  final double size;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeInCubic,
      builder: (_, v, child) {
        final p = Offset.lerp(from, to, v)!;
        return Positioned(
          left: p.dx,
          top: p.dy,
          width: size,
          height: size,
          child: IgnorePointer(
            child: Opacity(
              opacity: (1 - v * 0.8).clamp(0.0, 1.0),
              child: Transform.scale(scale: 1 - 0.35 * v, child: child),
            ),
          ),
        );
      },
      child: TilePaint(exp: ghost.exp, size: size),
    );
  }
}

class _FloatText extends StatelessWidget {
  const _FloatText({super.key, required this.text, required this.origin, required this.cell, required this.width});
  final FloatingText text;
  final Offset origin;
  final double cell;
  final double width;

  @override
  Widget build(BuildContext context) {
    final big = text.big;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 950),
      builder: (_, v, child) {
        final rise = Curves.easeOut.transform(v) * cell * (big ? 0.6 : 0.9);
        final opacity = v < 0.7 ? 1.0 : (1 - (v - 0.7) / 0.3);
        final scale = big ? Curves.elasticOut.transform((v * 2.2).clamp(0.0, 1.0)) : 1.0;
        return Positioned(
          left: big ? 0 : origin.dx - cell,
          width: big ? width : cell * 2,
          top: origin.dy - rise,
          child: IgnorePointer(
            child: Opacity(
              opacity: opacity.clamp(0.0, 1.0),
              child: Transform.scale(scale: scale, child: child),
            ),
          ),
        );
      },
      child: Text(
        text.text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: big ? cell * 0.62 : (text.danger ? cell * 0.42 : cell * 0.3),
          fontFamily: AppFonts.display, fontWeight: FontWeight.w700,
          fontStyle: big ? FontStyle.italic : FontStyle.normal,
          color: big ? AppColors.accent : (text.danger ? AppColors.danger : Colors.white),
          shadows: const [
            Shadow(color: Color(0xAA3B1E0C), offset: Offset(0, 3), blurRadius: 0),
            Shadow(color: Color(0x88000000), blurRadius: 8),
          ],
        ),
      ),
    );
  }
}

/// Pulsing gold ring around the hinted block.
class _HintRing extends StatefulWidget {
  const _HintRing();
  @override
  State<_HintRing> createState() => _HintRingState();
}

class _HintRingState extends State<_HintRing> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.gold, width: 3 + _c.value * 2),
          boxShadow: [BoxShadow(color: AppColors.gold.withAlpha((120 + 100 * _c.value).round()), blurRadius: 18)],
        ),
      ),
    );
  }
}

/// Glowing landing slot with a bouncing hand pointing at it.
class _HintTarget extends StatefulWidget {
  const _HintTarget({required this.size, required this.pointLeft});
  final double size;
  final bool pointLeft;

  @override
  State<_HintTarget> createState() => _HintTargetState();
}

class _HintTargetState extends State<_HintTarget> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(s * 0.2),
                color: AppColors.gold.withAlpha((40 + 50 * _c.value).round()),
                border: Border.all(color: AppColors.gold, width: 2.5),
              ),
            ),
          ),
          Positioned(
            left: s * 0.22,
            top: -s * (0.75 + 0.15 * _c.value),
            child: Icon(
              widget.pointLeft ? Icons.south_west_rounded : Icons.south_east_rounded,
              size: s * 0.3,
              color: AppColors.gold,
            ),
          ),
          Positioned(
            left: s * 0.3,
            top: s * (0.35 + 0.12 * _c.value),
            child: Icon(Icons.touch_app_rounded, size: s * 0.55, color: Colors.white, shadows: const [
              Shadow(color: Color(0xAA000000), blurRadius: 6),
            ]),
          ),
        ],
      ),
    );
  }
}