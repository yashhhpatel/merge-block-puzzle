import 'dart:math';

import 'board_logic.dart';
import 'level_config.dart';
import 'models.dart';

enum ObjectiveType { reachTile, score, breakIce, explodeBombs, openLocks, defeatBoss }

/// What the player must do to clear a level, optionally within a move
/// limit (0 = unlimited).
class Objective {
  const Objective(this.type, this.target, {this.moveLimit = 0});

  final ObjectiveType type;

  /// Tile exponent for [ObjectiveType.reachTile], points for score, a count
  /// for ice/bombs/locks; unused for bosses.
  final int target;
  final int moveLimit;

  bool get limited => moveLimit > 0;

  Map<String, dynamic> toJson() => {'t': type.index, 'v': target, 'm': moveLimit};

  factory Objective.fromJson(Map<String, dynamic> j) =>
      Objective(ObjectiveType.values[j['t'] as int], j['v'] as int, moveLimit: j['m'] as int? ?? 0);

  /// Objective for a regular (non-puzzle) level, rotating through goal types
  /// so consecutive levels feel different.
  static Objective forLevel(LevelConfig c) {
    if (c.isBoss) {
      // Later bosses must be beaten quickly.
      final limit = c.level >= 120 ? c.bossHp * 3 + 12 : 0;
      return Objective(ObjectiveType.defeatBoss, 0, moveLimit: limit);
    }
    final l = c.level;
    if (c.mode != GameMode.level || l < 6) return Objective(ObjectiveType.reachTile, c.goalExp);
    switch (l % 5) {
      case 0:
        return Objective(ObjectiveType.score, scoreTarget(c.goalExp));
      case 3:
        if (c.lockedCount > 0) {
          return Objective(ObjectiveType.openLocks, c.lockedCount, moveLimit: 20 + c.lockedCount * 10);
        }
        if (c.bombStart > 0 || c.rules.bombChance > 0) {
          final n = 2 + (l - Milestones.bomb) ~/ 40;
          return Objective(ObjectiveType.explodeBombs, min(n, 5), moveLimit: 30 + n * 8);
        }
        if (c.iceStart > 0) {
          return Objective(ObjectiveType.breakIce, c.iceStart, moveLimit: 12 + c.iceStart * 8);
        }
        return Objective(ObjectiveType.reachTile, c.goalExp);
      default:
        return Objective(ObjectiveType.reachTile, c.goalExp);
    }
  }

  /// Roughly half the points earned while building the goal tile, rounded
  /// to a friendly number.
  static int scoreTarget(int goalExp) {
    final raw = ((1 << goalExp) * max(2, goalExp - 4)) ~/ 2;
    final mag = pow(10, (log(raw) / ln10).floor() - 1).toInt();
    return max(mag, (raw ~/ mag) * mag);
  }
}

/// A fixed board with no rising rows and a goal reachable in [moves].
class PuzzleSetup {
  PuzzleSetup(this.board, this.goalExp, this.moves);
  final Board board;
  final int goalExp;
  final int moves;
}

/// Builds move-limited puzzle levels. Every puzzle is verified solvable by a
/// deterministic beam search, so the move limit is always fair.
class PuzzleGenerator {
  PuzzleGenerator._();

  static final Map<int, PuzzleSetup> _cache = {};

  static bool isPuzzleLevel(int l) =>
      l >= 8 && l % 7 == 1 && !LevelConfig.isBossLevel(l) && !LevelConfig.isGravityLevel(l);

  /// Spare moves on top of the solver's solution (tighter later).
  static int slackFor(int level) => level < 40 ? 3 : (level < 120 ? 2 : 1);

  static PuzzleSetup forLevel(LevelConfig c, int Function() nextId) {
    final cached = _cache[c.level];
    if (cached != null) return _clone(cached, nextId);
    PuzzleSetup? best;
    for (var attempt = 0; attempt < 12; attempt++) {
      final setup = _attempt(c, attempt);
      if (setup != null) {
        best = setup;
        break;
      }
    }
    // Practically unreachable fallback: a tiny but valid puzzle.
    best ??= _fallback(c);
    _cache[c.level] = best;
    return _clone(best, nextId);
  }

  static PuzzleSetup? _attempt(LevelConfig c, int attempt) {
    final rng = Random(c.seed * 31 + attempt);
    var id = 1;
    final b = Board(LevelConfig.cols, LevelConfig.rows);
    final hi = min(c.spawnHi, c.spawnLo + 3);
    for (var r = 0; r < 4; r++) {
      final exps = BoardLogic.generateRow(b, rng, c.spawnLo, hi);
      BoardLogic.rise(b, [for (final e in exps) Tile(id: -1, exp: e)], () => id++);
    }
    // Sprinkle the level's ice so puzzles use known mechanics too.
    if (c.iceStart > 0) {
      final tiles = [for (final cell in b.cells) cell.tile]..shuffle(rng);
      for (final t in tiles.take(min(c.iceStart, 2))) {
        t.ice = 2;
      }
    }
    final start = b.maxExp;
    final result = Solver.bestReachable(b, maxDepth: 9, beam: 24);
    if (result.exp < start + 2 || result.depth < 3) return null;
    return PuzzleSetup(b, result.exp, result.depth + slackFor(c.level));
  }

  static PuzzleSetup _fallback(LevelConfig c) {
    var id = 1;
    final b = Board(LevelConfig.cols, LevelConfig.rows);
    BoardLogic.rise(b, [for (final e in const [1, 2, 1, 2, 3]) Tile(id: -1, exp: e)], () => id++);
    BoardLogic.rise(b, [for (final e in const [2, 1, 3, 1, 2]) Tile(id: -1, exp: e)], () => id++);
    final r = Solver.bestReachable(b);
    return PuzzleSetup(b, max(r.exp, 2), max(r.depth, 1) + 2);
  }

  static PuzzleSetup _clone(PuzzleSetup s, int Function() nextId) {
    final b = Board(s.board.cols, s.board.rows);
    for (var c = 0; c < s.board.cols; c++) {
      for (final t in s.board.columns[c]) {
        b.columns[c].add(Tile(id: nextId(), exp: t.exp, ice: t.ice, bomb: t.bomb, enter: Enter.fromBelow));
      }
    }
    return PuzzleSetup(b, s.goalExp, s.moves);
  }
}

/// Deterministic beam search over moves (with full merge resolution, no
/// rising rows).
class Solver {
  Solver._();

  static void resolve(Board b) {
    while (!BoardLogic.mergeOnce(b, const {}).isEmpty) {}
  }

  static ({int exp, int depth}) bestReachable(Board start, {int maxDepth = 8, int beam = 24}) {
    var frontier = [start];
    var bestExp = start.maxExp;
    var bestDepth = 0;
    for (var d = 1; d <= maxDepth; d++) {
      final seen = <String>{};
      final next = <Board>[];
      for (final b in frontier) {
        for (var f = 0; f < b.cols; f++) {
          for (var t = 0; t < b.cols; t++) {
            if (!BoardLogic.canMove(b, f, t)) continue;
            final nb = b.copy();
            final moved = BoardLogic.move(nb, f, t);
            while (!BoardLogic.mergeOnce(nb, {moved.id}).isEmpty) {}
            final key = _signature(nb);
            if (seen.add(key)) next.add(nb);
          }
        }
      }
      if (next.isEmpty) break;
      next.sort((a, z) => _score(z).compareTo(_score(a)));
      final top = next.first.maxExp;
      if (top > bestExp) {
        bestExp = top;
        bestDepth = d;
      }
      frontier = next.take(beam).toList();
    }
    return (exp: bestExp, depth: bestDepth);
  }

  static int _score(Board b) {
    var sum = 0;
    for (final c in b.cells) {
      if (c.tile.countsForValue) sum += 1 << c.tile.exp;
    }
    return b.maxExp * 100000 + b.emptyCells * 1000 + min(sum, 999);
  }

  static String _signature(Board b) => [
        for (final col in b.columns) col.map((t) => '${t.exp}${t.ice}').join(',')
      ].join('|');
}
