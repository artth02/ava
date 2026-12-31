/// Reads the optional fields of a source's rows, and remembers every value it
/// couldn't read.
///
/// The sources are other people's work and change without notice: one ship
/// part whose grade came as a number stopped every build of 5.0.0. So a value
/// of the wrong type costs that value alone, never the row or the build, and
/// it is never dropped silently: the quality gate names each one in the
/// report, and stops the build when a field broke widely
/// (`unreadableFindings`, `corpus_gate.dart`). What a row can't do without
/// (its id) is not read here: the parsers throw on it.
///
/// Pure Dart, no I/O.
library;

/// How many examples of an unreadable value are kept per field.
const int kFieldExamples = 5;

/// One field's tally: values read, values that couldn't be, and a few of them.
class FieldCount {
  FieldCount({this.read = 0, this.unreadable = 0, List<String>? examples}) : examples = examples ?? [];

  int read;
  int unreadable;

  /// "ARMR_ANVL_Liberator = 5", at most [kFieldExamples].
  final List<String> examples;

  int get values => read + unreadable;
}

/// Every field's tally over one fetch, by "item.grade".
class FieldLog {
  final _counts = <String, FieldCount>{};

  /// The reader for one row of [what] ("item", "ship").
  RowFields row(String what, String id) => RowFields._(this, what, id);

  /// A whole list of a source: [came] of the [total] rows it says it has.
  void list(String name, {required int came, required int total}) {
    final count = _counts.putIfAbsent('list.$name', FieldCount.new)..read += came;
    if (came >= total) return;
    count.unreadable += total - came;
    if (count.examples.length < kFieldExamples) count.examples.add('${total - came} never came');
  }

  /// The fields with at least one value that couldn't be read.
  Map<String, FieldCount> get unreadable => {
        for (final e in _counts.entries)
          if (e.value.unreadable > 0) e.key: e.value,
      };

  Map<String, dynamic> toJson() => {
        for (final e in unreadable.entries)
          e.key: {'read': e.value.read, 'unreadable': e.value.unreadable, 'examples': e.value.examples},
      };

  /// What [toJson] wrote; throws [FormatException] on anything else.
  static Map<String, FieldCount> parse(Map<String, dynamic> json) => {
        for (final e in json.entries)
          e.key: switch (e.value) {
            {'read': final int read, 'unreadable': final int unreadable, 'examples': final List<dynamic> examples} =>
              FieldCount(read: read, unreadable: unreadable, examples: examples.cast<String>()),
            _ => throw FormatException('fields: "${e.key}" is not a tally'),
          },
      };
}

/// Reads one row's optional fields. Each reader gives null (or an empty list)
/// for a value that isn't there, which is normal and not counted, and for one
/// it can't read, which is.
class RowFields {
  RowFields._(this._log, this._what, this._id);

  final FieldLog _log;
  final String _what;
  final String _id;

  /// The groups already counted for this row: a dozen stats are read out of
  /// one `emission`, which is still one value.
  final _groups = <(String, Object?)>{};

  FieldCount _count(String field) => _log._counts.putIfAbsent('$_what.$field', FieldCount.new);

  /// Nothing there. The API writes an empty object as `[]`.
  static bool _absent(Object? v) =>
      v == null || (v is String && v.isEmpty) || (v is List && v.isEmpty) || (v is Map && v.isEmpty);

  /// Counts [v] as a value of [field] nobody could read.
  void unreadable(String field, Object? v) {
    final count = _count(field)..unreadable += 1;
    if (count.examples.length >= kFieldExamples) return;
    final text = '$v';
    count.examples.add('$_id = ${text.length > 40 ? '${text.substring(0, 40)}…' : text}');
  }

  T? _read<T extends Object>(String field, Object? v, T? Function(Object v) as) {
    if (_absent(v)) return null;
    final value = as(v!);
    if (value == null) {
      unreadable(field, v);
    } else {
      _count(field).read++;
    }
    return value;
  }

  String? text(String field, Object? v) => _read(field, v, (v) => v is String ? v : null);

  num? number(String field, Object? v) => _read(field, v, (v) => v is num ? v : null);

  bool? flag(String field, Object? v) => _read(field, v, (v) => v is bool ? v : null);

  /// A text the source also writes as a number (a ship's size class).
  String? label(String field, Object? v) => _read(field, v, (v) => v is String || v is num ? '$v' : null);

  /// An object holding other fields, counted once per row.
  Map<String, dynamic>? group(String field, Object? v) {
    if (!_groups.add((field, v))) return v is Map && v.isNotEmpty ? v.cast<String, dynamic>() : null;
    return _read(field, v, (v) => v is Map ? v.cast<String, dynamic>() : null);
  }

  /// A list of objects. An entry that isn't one is left out and counted.
  List<Map<String, dynamic>> maps(String field, Object? v) {
    if (_absent(v)) return const [];
    if (v is! List) {
      unreadable(field, v);
      return const [];
    }
    return [
      for (final e in v) ?_read(field, e, (e) => e is Map ? e.cast<String, dynamic>() : null),
    ];
  }

  /// A list of texts, read like [maps].
  List<String> texts(String field, Object? v) {
    if (_absent(v)) return const [];
    if (v is! List) {
      unreadable(field, v);
      return const [];
    }
    return [for (final e in v) ?text(field, e)];
  }

  /// The raw value at a dotted [path] ("shield.max_health") in [json], or null
  /// when a step is missing. A step that is there but holds no fields counts
  /// as unreadable.
  Object? at(Map<dynamic, dynamic>? json, String path) {
    final steps = path.split('.');
    Object? node = json;
    for (var i = 0; i < steps.length; i++) {
      final group = i == 0 ? json : this.group(steps.take(i).join('.'), node);
      if (group == null) return null;
      node = group[steps[i]];
    }
    return node;
  }
}
