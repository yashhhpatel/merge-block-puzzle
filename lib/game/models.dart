/// Core data types for the merge board.
///
/// The board is stored as [Board.columns]: a list of column stacks where
/// index 0 is the bottom cell. Gravity is therefore implicit — a column can
/// never have gaps.
library;

enum Enter { none, fromBelow, fromAbove }

class Tile {
  Tile({
    required this.id,
    required this.exp,
    this.enter = Enter.none,
    this.ice = 0,
    this.bomb = false,
    this.wild = false,
    this.lockExp = 0,
    this.bossHp = 0,
    this.bossMaxHp = 0,
  });

  /// Unique, stable id used as an animation key.
  final int id;

  /// Value is `2^exp` (exp 1 → 2, exp 11 → 2048).
  int exp;

  /// How the tile should animate in on its first frame.
  Enter enter;

  /// Ice layers: 2 = frozen, 1 = cracked, 0 = free. Frozen tiles can't
  /// move or merge; each merge next to them removes a layer.
  int ice;

  /// Clears the 3×3 area around it when it merges.
  bool bomb;

  /// Copies the value of a neighbour, then merges with it.
  bool wild;

  /// If > 0 the tile is locked until a tile of `2^lockExp` exists.
  int lockExp;

  /// Boss block health; > 0 means this tile is the boss.
  int bossHp;
  int bossMaxHp;

  /// Bumped on merges/cracks/hits to trigger the pop animation.
  int pulse = 0;

  bool get isBoss => bossHp > 0;
  bool get isLocked => lockExp > 0;
  bool get isFrozen => ice > 0;

  /// Can the player pick this tile up?
  bool get movable => !isFrozen && !isLocked && !isBoss;

  /// Can this tile join a merge group (wilds resolve first)?
  bool get mergeable => movable && !wild;

  /// Counts towards goals / highest-block stats.
  bool get countsForValue => !isLocked && !isBoss && !wild;

  int get value => 1 << exp;

  Tile copy() => Tile(
        id: id,
        exp: exp,
        ice: ice,
        bomb: bomb,
        wild: wild,
        lockExp: lockExp,
        bossHp: bossHp,
        bossMaxHp: bossMaxHp,
      )..pulse = pulse;

  Map<String, dynamic> toJson() => {
        'i': id,
        'e': exp,
        if (ice > 0) 'ice': ice,
        if (bomb) 'b': 1,
        if (wild) 'w': 1,
        if (lockExp > 0) 'l': lockExp,
        if (bossHp > 0) 'hp': bossHp,
        if (bossMaxHp > 0) 'mhp': bossMaxHp,
      };

  factory Tile.fromJson(Map<String, dynamic> j) => Tile(
        id: j['i'] as int,
        exp: j['e'] as int,
        ice: j['ice'] as int? ?? 0,
        bomb: j['b'] == 1,
        wild: j['w'] == 1,
        lockExp: j['l'] as int? ?? 0,
        bossHp: j['hp'] as int? ?? 0,
        bossMaxHp: j['mhp'] as int? ?? 0,
      );
}

class Board {
  Board(this.cols, this.rows) : columns = List.generate(cols, (_) => <Tile>[]);

  Board._raw(this.cols, this.rows, this.columns);

  final int cols;
  final int rows;
  final List<List<Tile>> columns;

  int height(int c) => columns[c].length;
  bool isFull(int c) => columns[c].length >= rows;
  bool get isEmpty => columns.every((c) => c.isEmpty);
  int get tileCount => columns.fold(0, (s, c) => s + c.length);
  int get emptyCells => cols * rows - tileCount;

  Tile? at(int c, int r) {
    if (c < 0 || c >= cols || r < 0) return null;
    final col = columns[c];
    return r < col.length ? col[r] : null;
  }

  /// Highest value among regular tiles (locks, bosses and wilds excluded).
  int get maxExp {
    var m = 0;
    for (final col in columns) {
      for (final t in col) {
        if (t.countsForValue && t.exp > m) m = t.exp;
      }
    }
    return m;
  }

  Tile? get boss {
    for (final col in columns) {
      for (final t in col) {
        if (t.isBoss) return t;
      }
    }
    return null;
  }

  Iterable<({Tile tile, int c, int r})> get cells sync* {
    for (var c = 0; c < cols; c++) {
      for (var r = 0; r < columns[c].length; r++) {
        yield (tile: columns[c][r], c: c, r: r);
      }
    }
  }

  ({int c, int r})? find(int id) {
    for (var c = 0; c < cols; c++) {
      final i = columns[c].indexWhere((t) => t.id == id);
      if (i >= 0) return (c: c, r: i);
    }
    return null;
  }

  Board copy() => Board._raw(cols, rows, [for (final col in columns) [for (final t in col) t.copy()]]);

  Map<String, dynamic> toJson() => {
        'cols': cols,
        'rows': rows,
        'data': [
          for (final col in columns) [for (final t in col) t.toJson()]
        ],
      };

  factory Board.fromJson(Map<String, dynamic> j) {
    final data = (j['data'] as List)
        .map((col) => (col as List).map((t) => Tile.fromJson(Map<String, dynamic>.from(t as Map))).toList())
        .toList();
    return Board._raw(j['cols'] as int, j['rows'] as int, data);
  }
}

/// A tile leaving the board: absorbed by a merge (flies to the survivor),
/// blown up, or smashed (fades in place).
class MergeGhost {
  MergeGhost({
    required this.key,
    required this.exp,
    required this.fromC,
    required this.fromR,
    required this.toC,
    required this.toR,
    this.blast = false,
  });

  final int key;
  final int exp;
  final int fromC, fromR, toC, toR;
  final bool blast;
}

/// Floating text such as score popups and combo callouts.
class FloatingText {
  FloatingText({
    required this.key,
    required this.text,
    required this.c,
    required this.r,
    this.big = false,
    this.danger = false,
  });

  final int key;
  final String text;
  final double c, r;
  final bool big;
  final bool danger;
}
