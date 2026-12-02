import 'dart:math';

import 'models.dart';

/// Result of merging one connected group of equal tiles.
class MergeResult {
  MergeResult({required this.target, required this.absorbed, required this.points});

  final Tile target;
  final List<({Tile tile, int c, int r})> absorbed;
  final int points;
}

/// Pure board rules, independent of Flutter so they can be unit tested.
class BoardLogic {
  BoardLogic._();

  /// Returns every orthogonally connected group of 2+ tiles with equal value.
  static List<List<({Tile tile, int c, int r})>> findGroups(Board b) {
    final seen = <int>{};
    final groups = <List<({Tile tile, int c, int r})>>[];
    for (final cell in b.cells) {
      if (seen.contains(cell.tile.id)) continue;
      final group = <({Tile tile, int c, int r})>[];
      final stack = [cell];
      seen.add(cell.tile.id);
      while (stack.isNotEmpty) {
        final cur = stack.removeLast();
        group.add(cur);
        for (final (dc, dr) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final nc = cur.c + dc, nr = cur.r + dr;
          final n = b.at(nc, nr);
          if (n != null && !seen.contains(n.id) && n.exp == cur.tile.exp) {
            seen.add(n.id);
            stack.add((tile: n, c: nc, r: nr));
          }
        }
      }
      if (group.length >= 2) groups.add(group);
    }
    return groups;
  }

  /// Merges all current groups at once. A group of n tiles becomes one tile
  /// worth `value * 2^(n-1)`. The survivor is the lowest tile, preferring a
  /// tile in [focus] (the one the player just moved), then the leftmost.
  ///
  /// Returns the merges that happened; the board is mutated in place.
  static List<MergeResult> mergeOnce(Board b, Set<int> focus, {int chain = 1}) {
    final groups = findGroups(b);
    if (groups.isEmpty) return const [];
    final results = <MergeResult>[];
    final remove = <int>{};
    for (final g in groups) {
      g.sort((a, z) {
        if (a.r != z.r) return a.r.compareTo(z.r);
        final fa = focus.contains(a.tile.id) ? 0 : 1;
        final fz = focus.contains(z.tile.id) ? 0 : 1;
        if (fa != fz) return fa.compareTo(fz);
        return a.c.compareTo(z.c);
      });
      final target = g.first.tile;
      target.exp += g.length - 1;
      target.pulse++;
      final absorbed = g.sublist(1);
      remove.addAll(absorbed.map((e) => e.tile.id));
      results.add(MergeResult(
        target: target,
        absorbed: absorbed,
        points: target.value * chain,
      ));
    }
    for (final col in b.columns) {
      col.removeWhere((t) => remove.contains(t.id));
    }
    return results;
  }

  /// Whether moving the top tile of [from] onto [to] is allowed.
  static bool canMove(Board b, int from, int to) =>
      from != to && b.height(from) > 0 && !b.isFull(to);

  static Tile move(Board b, int from, int to) {
    final t = b.columns[from].removeLast();
    b.columns[to].add(t);
    return t;
  }

  /// Exponents for a new bottom row: random within [lo, hi], avoiding an
  /// immediate match with the left neighbour or the tile that will sit above.
  static List<int> generateRow(Board b, Random rng, int lo, int hi) {
    final row = <int>[];
    for (var c = 0; c < b.cols; c++) {
      final above = b.at(c, 0)?.exp;
      final left = c > 0 ? row[c - 1] : null;
      final options = [
        for (var e = lo; e <= hi; e++)
          if (e != above && e != left) e
      ];
      row.add(options.isEmpty ? lo : options[rng.nextInt(options.length)]);
    }
    return row;
  }

  /// Pushes a new row in at the bottom. Returns false if any column would
  /// overflow (the board is left untouched in that case).
  static bool canRise(Board b) => b.columns.every((c) => c.length < b.rows);

  static void rise(Board b, List<int> exps, int Function() nextId) {
    for (var c = 0; c < b.cols; c++) {
      b.columns[c].insert(0, Tile(id: nextId(), exp: exps[c], risen: true));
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
