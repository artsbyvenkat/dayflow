import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:uuid/uuid.dart';

/// Offline-first document store.
///
/// Every record is a JSON document in a collection (tasks, clients, projects,
/// items, days, ...). Everything is saved to SQLite on the device first, so the
/// app works with no internet. [SyncService] pushes changed rows to Supabase and
/// pulls other devices' changes. Conflicts: the newest write wins.
class Store extends ChangeNotifier {
  Store._(this._db) {
    _load();
  }

  final Database _db;
  final Map<String, Map<String, Map<String, dynamic>>> _cols = {};
  final Map<String, int> _updated = {};
  VoidCallback? onLocalChange;

  static Future<Store> open() async {
    final dir = await getApplicationSupportDirectory();
    await Directory(dir.path).create(recursive: true);
    final db = sqlite3.open(p.join(dir.path, 'dayflow.db'));
    db.execute('''
      CREATE TABLE IF NOT EXISTS docs(
        col TEXT NOT NULL, id TEXT NOT NULL, data TEXT NOT NULL,
        updated INTEGER NOT NULL, deleted INTEGER NOT NULL DEFAULT 0, dirty INTEGER NOT NULL DEFAULT 1,
        PRIMARY KEY(col, id));
      CREATE TABLE IF NOT EXISTS meta(k TEXT PRIMARY KEY, v TEXT);
    ''');
    return Store._(db);
  }

  /// For tests.
  static Store memory() {
    final db = sqlite3.openInMemory();
    db.execute('''
      CREATE TABLE docs(col TEXT NOT NULL, id TEXT NOT NULL, data TEXT NOT NULL,
        updated INTEGER NOT NULL, deleted INTEGER NOT NULL DEFAULT 0, dirty INTEGER NOT NULL DEFAULT 1,
        PRIMARY KEY(col, id));
      CREATE TABLE meta(k TEXT PRIMARY KEY, v TEXT);''');
    return Store._(db);
  }

  void _load() {
    for (final r in _db.select('SELECT col, id, data, updated FROM docs WHERE deleted = 0')) {
      final col = r['col'] as String, id = r['id'] as String;
      (_cols[col] ??= {})[id] = {...jsonDecode(r['data'] as String) as Map<String, dynamic>, 'id': id};
      _updated['$col/$id'] = r['updated'] as int;
    }
  }

  static String newId() => const Uuid().v4().replaceAll('-', '').substring(0, 16);

  List<Map<String, dynamic>> list(String col) => (_cols[col]?.values.toList() ?? []);
  Map<String, dynamic>? get(String col, String id) => _cols[col]?[id];

  int _now() => DateTime.now().millisecondsSinceEpoch;

  void put(String col, String id, Map<String, dynamic> data) {
    final d = Map<String, dynamic>.from(data)..remove('id');
    final t = _now();
    _db.execute('INSERT OR REPLACE INTO docs(col,id,data,updated,deleted,dirty) VALUES(?,?,?,?,0,1)', [col, id, jsonEncode(d), t]);
    (_cols[col] ??= {})[id] = {...d, 'id': id};
    _updated['$col/$id'] = t;
    notifyListeners();
    onLocalChange?.call();
  }

  String add(String col, Map<String, dynamic> data) {
    final id = newId();
    put(col, id, data);
    return id;
  }

  /// Shallow-merges [changes] into the document; nested maps merge one level.
  void patch(String col, String id, Map<String, dynamic> changes) {
    final cur = Map<String, dynamic>.from(get(col, id) ?? {});
    changes.forEach((k, v) {
      if (v is Map && cur[k] is Map) {
        cur[k] = {...(cur[k] as Map), ...v};
      } else {
        cur[k] = v;
      }
    });
    put(col, id, cur);
  }

  void delete(String col, String id) {
    _db.execute('UPDATE docs SET deleted=1, dirty=1, updated=? WHERE col=? AND id=?', [_now(), col, id]);
    _cols[col]?.remove(id);
    notifyListeners();
    onLocalChange?.call();
  }

  // ---- sync support ----
  List<Map<String, dynamic>> dirtyRows() => [
        for (final r in _db.select('SELECT col,id,data,updated,deleted FROM docs WHERE dirty=1'))
          {
            'col': r['col'],
            'id': r['id'],
            'data': jsonDecode(r['data'] as String),
            'updated_at': r['updated'],
            'deleted': (r['deleted'] as int) == 1,
          }
      ];

  void markClean(List<Map<String, dynamic>> rows) {
    for (final r in rows) {
      _db.execute('UPDATE docs SET dirty=0 WHERE col=? AND id=? AND updated=?', [r['col'], r['id'], r['updated_at']]);
    }
  }

  /// Applies a row from the server if it is newer than ours.
  bool applyRemote(Map<String, dynamic> r) {
    final col = r['col'] as String, id = r['id'] as String;
    final t = (r['updated_at'] as num).toInt();
    final mine = _db.select('SELECT updated, dirty FROM docs WHERE col=? AND id=?', [col, id]);
    if (mine.isNotEmpty && (mine.first['updated'] as int) >= t) return false;
    final deleted = r['deleted'] == true;
    final data = Map<String, dynamic>.from((r['data'] as Map?) ?? {});
    _db.execute('INSERT OR REPLACE INTO docs(col,id,data,updated,deleted,dirty) VALUES(?,?,?,?,?,0)',
        [col, id, jsonEncode(data), t, deleted ? 1 : 0]);
    if (deleted) {
      _cols[col]?.remove(id);
    } else {
      (_cols[col] ??= {})[id] = {...data, 'id': id};
    }
    _updated['$col/$id'] = t;
    return true;
  }

  void notifyRemote() => notifyListeners();

  String? meta(String k) {
    final r = _db.select('SELECT v FROM meta WHERE k=?', [k]);
    return r.isEmpty ? null : r.first['v'] as String?;
  }

  void setMeta(String k, String? v) {
    if (v == null) {
      _db.execute('DELETE FROM meta WHERE k=?', [k]);
    } else {
      _db.execute('INSERT OR REPLACE INTO meta(k,v) VALUES(?,?)', [k, v]);
    }
  }

  /// Full copy of the user's data, for export.
  Map<String, dynamic> exportAll() => {for (final e in _cols.entries) e.key: e.value.values.toList()};

  @visibleForTesting
  int rowCount() => _db.select('SELECT COUNT(*) c FROM docs').first['c'] as int;
}
