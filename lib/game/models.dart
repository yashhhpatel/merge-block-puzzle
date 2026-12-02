/// Core data types for the merge board.
///
/// The board is stored as [Board.columns]: a list of column stacks where
/// index 0 is the bottom cell. Gravity is therefore implicit — a column can
/// never have gaps.
library;

class Tile {
  Tile({required this.id, required this.exp, this.risen = false});

  /// Unique, stable id used as an animation key.
  final int id;

  /// Value is `2^exp` (exp 1 → 2, exp 11 → 2048).
  int exp;

  /// True for tiles that entered from the rising bottom row this turn.
  bool risen;

  /// Bumped each time this tile absorbs a merge, to trigger the pop animation.
  int pulse = 0;

  int get value => 1 << exp;

  Tile copy() => Tile(id: id, exp: exp, risen: false)..pulse = pulse;

  Map<String, dynamic> toJson() => {'i': id, 'e': exp};

  factory Tile.fromJson(Map<String, dynamic> j) =>
      Tile(id: j['i'] as int, exp: j['e'] as int);
}

class Board {
  Board(this.cols, this.rows)
      : columns = List.generate(cols, (_) => <Tile>[]);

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

  int get maxExp {
    var m = 0;
    for (final col in columns) {
      for (final t in col) {
        if (t.exp > m) m = t.exp;
      }
    }
    return m;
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

  Board copy() =>
      Board._raw(cols, rows, [for (final col in columns) [for (final t in col) t.copy()]]);

  Map<String, dynamic> toJson() => {
        'cols': cols,
        'rows': rows,
        'data': [
          for (final col in columns) [for (final t in col) t.toJson()]
        ],
      };

  factory Board.fromJson(Map<String, dynamic> j) {
    final data = (j['data'] as List)
        .map((col) => (col as List)
            .map((t) => Tile.fromJson(Map<String, dynamic>.from(t as Map)))
            .toList())
        .toList();
    return Board._raw(j['cols'] as int, j['rows'] as int, data);
  }
}

/// A tile that is being absorbed by a merge: it flies from its cell to the
/// surviving tile's cell and fades out.
class MergeGhost {
  MergeGhost({
    required this.key,
    required this.exp,
    required this.fromC,
    required this.fromR,
    required this.toC,
    required this.toR,
  });

  final int key;
  final int exp;
  final int fromC, fromR, toC, toR;
}

/// Floating text such as score popups and combo callouts.
class FloatingText {
  FloatingText({
    required this.key,
    required this.text,
    required this.c,
    required this.r,
    this.big = false,
  });

  final int key;
  final String text;
  final double c, r;
  final bool big;
}
