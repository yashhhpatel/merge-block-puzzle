import 'dart:math';

import 'models.dart';

typedef Cell = ({Tile tile, int c, int r});

/// Result of merging one connected group of equal tiles.
class MergeResult {
  MergeResult({required this.target, required this.targetC, required this.targetR, required this.absorbed, required this.points});

  final Tile target;
  final int targetC, targetR;
  final List<Cell> absorbed;
  final int points;
}

/// Everything that happened in one simultaneous merge pass.
class MergePass {
  final List<MergeResult> merges = [];
  final List<Cell> exploded = [];
  final List<({int c, int r})> blasts = [];
  final List<Tile> cracked = [];
  final List<Tile> wildsResolved = [];
  final List<Tile> unlocked = [];
  int iceBroken = 0;
  int bossDamage = 0;
  ({int c, int r})? bossPos;
  bool bossKilled = false;
  int bonusPoints = 0;

  bool get isEmpty => merges.isEmpty;
  int get points => merges.fold(0, (s, m) => s + m.points) + bonusPoints;
}

/// Spawn options for new rows (driven by the level's mechanics).
class SpawnRules {
  const SpawnRules({this.iceChance = 0, this.bombChance = 0, this.wildChance = 0});
  final double iceChance;
  final double bombChance;
  final double wildChance;

  static const none = SpawnRules();
}

/// Pure board rules, independent of Flutter so they can be unit tested.
class BoardLogic {
  BoardLogic._();

  static const _orth = [(1, 0), (-1, 0), (0, 1), (0, -1)];

  /// Every orthogonally connected group of 2+ mergeable tiles with equal value.
  static List<List<Cell>> findGroups(Board b) {
    final seen = <int>{};
    final groups = <List<Cell>>[];
    for (final cell in b.cells) {
      if (!cell.tile.mergeable || seen.contains(cell.tile.id)) continue;
      final group = <Cell>[];
      final stack = [cell];
      seen.add(cell.tile.id);
      while (stack.isNotEmpty) {
        final cur = stack.removeLast();
        group.add(cur);
        for (final (dc, dr) in _orth) {
          final nc = cur.c + dc, nr = cur.r + dr;
          final n = b.at(nc, nr);
          if (n != null && n.mergeable && !seen.contains(n.id) && n.exp == cur.tile.exp) {
            seen.add(n.id);
            stack.add((tile: n, c: nc, r: nr));
          }
        }
      }
      if (group.length >= 2) groups.add(group);
    }
    return groups;
  }

  /// Wild tiles copy their highest mergeable neighbour.
  static List<Tile> resolveWilds(Board b) {
    final out = <Tile>[];
    for (final cell in b.cells.toList()) {
      final t = cell.tile;
      if (!t.wild || !t.movable) continue;
      Tile? best;
      for (final (dc, dr) in _orth) {
        final n = b.at(cell.c + dc, cell.r + dr);
        if (n != null && n.mergeable && (best == null || n.exp > best.exp)) best = n;
      }
      if (best != null) {
        t
          ..wild = false
          ..exp = best.exp
          ..pulse += 1;
        out.add(t);
      }
    }
    return out;
  }

  /// Merges all current groups at once and applies every side effect
  /// (bombs, ice, boss damage, unlocking). A group of n tiles becomes one
  /// tile worth `value * 2^(n-1)`. The survivor is the lowest tile,
  /// preferring a tile in [focus] (the one the player just moved).
  static MergePass mergeOnce(Board b, Set<int> focus, {int chain = 1}) {
    final pass = MergePass();
    final wilds = resolveWilds(b);
    pass.wildsResolved.addAll(wilds);
    final f = {...focus, for (final w in wilds) w.id};

    final groups = findGroups(b);
    if (groups.isEmpty) return pass;

    final remove = <int>{};
    final crackIds = <int>{};
    final blastCenters = <({int c, int r, int targetId})>[];
    var damage = 0;

    for (final g in groups) {
      g.sort((a, z) {
        if (a.r != z.r) return a.r.compareTo(z.r);
        final fa = f.contains(a.tile.id) ? 0 : 1;
        final fz = f.contains(z.tile.id) ? 0 : 1;
        if (fa != fz) return fa.compareTo(fz);
        return a.c.compareTo(z.c);
      });
      final first = g.first;
      final target = first.tile;
      final hadBomb = g.any((e) => e.tile.bomb);
      target.exp += g.length - 1;
      target.pulse++;
      target.bomb = false;
      final absorbed = g.sublist(1);
      remove.addAll(absorbed.map((e) => e.tile.id));
      pass.merges.add(MergeResult(
        target: target,
        targetC: first.c,
        targetR: first.r,
        absorbed: absorbed,
        points: target.value * chain,
      ));
      if (hadBomb) blastCenters.add((c: first.c, r: first.r, targetId: target.id));

      var hitsBoss = false;
      for (final m in g) {
        for (final (dc, dr) in _orth) {
          final n = b.at(m.c + dc, m.r + dr);
          if (n == null) continue;
          if (n.isFrozen) crackIds.add(n.id);
          if (n.isBoss) {
            hitsBoss = true;
            pass.bossPos = (c: m.c + dc, r: m.r + dr);
          }
        }
      }
      if (hitsBoss) damage += 1 + (g.length - 2);
    }

    // Bombs: wipe the 3×3 around the merge spot.
    for (final bc in blastCenters) {
      pass.blasts.add((c: bc.c, r: bc.r));
      for (var dc = -1; dc <= 1; dc++) {
        for (var dr = -1; dr <= 1; dr++) {
          final t = b.at(bc.c + dc, bc.r + dr);
          if (t == null || t.id == bc.targetId || remove.contains(t.id)) continue;
          if (t.isBoss) {
            damage += 2;
            pass.bossPos = (c: bc.c + dc, r: bc.r + dr);
            continue;
          }
          remove.add(t.id);
          pass.exploded.add((tile: t, c: bc.c + dc, r: bc.r + dr));
          pass.bonusPoints += t.isLocked ? 0 : t.value ~/ 2;
        }
      }
    }

    for (final cell in b.cells) {
      if (crackIds.contains(cell.tile.id) && !remove.contains(cell.tile.id)) {
        final t = cell.tile;
        t.ice -= 1;
        t.pulse++;
        pass.cracked.add(t);
        if (t.ice == 0) pass.iceBroken++;
      }
    }

    if (damage > 0) {
      final boss = b.boss;
      if (boss != null) {
        boss.bossHp = max(0, boss.bossHp - damage);
        boss.pulse++;
        pass.bossDamage = damage;
        if (boss.bossHp == 0) {
          pass.bossKilled = true;
          remove.add(boss.id);
        }
      }
    }

    for (final col in b.columns) {
      col.removeWhere((t) => remove.contains(t.id));
    }

    final top = b.maxExp;
    for (final cell in b.cells) {
      final t = cell.tile;
      if (t.isLocked && t.lockExp <= top) {
        t.lockExp = 0;
        t.pulse++;
        pass.unlocked.add(t);
      }
    }
    return pass;
  }

  /// Whether moving the top tile of [from] onto [to] is allowed.
  static bool canMove(Board b, int from, int to) =>
      from != to && b.height(from) > 0 && b.columns[from].last.movable && !b.isFull(to);

  static Tile move(Board b, int from, int to) {
    final t = b.columns[from].removeLast();
    b.columns[to].add(t);
    return t;
  }

  /// Exponents for a new row: random within [lo, hi], avoiding an immediate
  /// match with the left neighbour or the tile it will touch vertically
  /// (the bottom tile, or the top tile when [onTop]).
  static List<int> generateRow(Board b, Random rng, int lo, int hi, {bool onTop = false}) {
    final row = <int>[];
    for (var c = 0; c < b.cols; c++) {
      final touch = onTop ? (b.height(c) > 0 ? b.columns[c].last : null) : b.at(c, 0);
      final vertical = touch?.exp;
      final left = c > 0 ? row[c - 1] : null;
      final options = [
        for (var e = lo; e <= hi; e++)
          if (e != vertical && e != left) e
      ];
      row.add(options.isEmpty ? lo : options[rng.nextInt(options.length)]);
    }
    return row;
  }

  /// Turns exponents into prototype tiles (id -1) with special blocks mixed
  /// in according to [rules]. At most one special per row keeps it fair.
  static List<Tile> decorateRow(List<int> exps, Random rng, SpawnRules rules) {
    final row = [for (final e in exps) Tile(id: -1, exp: e)];
    final roll = rng.nextDouble();
    final slot = rng.nextInt(row.length);
    if (roll < rules.wildChance) {
      row[slot]
        ..wild = true
        ..exp = 0;
    } else if (roll < rules.wildChance + rules.bombChance) {
      row[slot].bomb = true;
    } else if (roll < rules.wildChance + rules.bombChance + rules.iceChance) {
      row[slot].ice = 2;
    }
    return row;
  }

  /// A row can enter only if every column has room for one more tile.
  static bool canRise(Board b) => b.columns.every((c) => c.length < b.rows);

  /// Pushes a new row in at the bottom, or drops it on top when [fromTop]
  /// (gravity-flip levels).
  static void rise(Board b, List<Tile> protos, int Function() nextId, {bool fromTop = false}) {
    for (var c = 0; c < b.cols; c++) {
      final p = protos[c];
      final t = Tile(
        id: nextId(),
        exp: p.exp,
        ice: p.ice,
        bomb: p.bomb,
        wild: p.wild,
        enter: fromTop ? Enter.fromAbove : Enter.fromBelow,
      );
      fromTop ? b.columns[c].add(t) : b.columns[c].insert(0, t);
    }
  }

  static bool hasAnyMove(Board b) {
    for (var f = 0; f < b.cols; f++) {
      for (var t = 0; t < b.cols; t++) {
        if (canMove(b, f, t)) return true;
      }
    }
    return false;
  }
}
