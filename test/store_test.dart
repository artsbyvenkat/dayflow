import 'package:dayflow/data/store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('put, patch, delete and sync bookkeeping', () {
    final s = Store.memory();
    final id = s.add('tasks', {'title': 'Edit Reel 06', 'est': 90});
    expect(s.get('tasks', id)!['title'], 'Edit Reel 06');
    s.patch('tasks', id, {'act': 600});
    expect(s.get('tasks', id)!['est'], 90);
    expect(s.dirtyRows().length, 1);
    s.markClean(s.dirtyRows());
    expect(s.dirtyRows(), isEmpty);
    s.delete('tasks', id);
    expect(s.list('tasks'), isEmpty);
    expect(s.dirtyRows().single['deleted'], true);
  });

  test('remote rows only win when newer', () {
    final s = Store.memory();
    final id = s.add('tasks', {'title': 'local'});
    final old = {'col': 'tasks', 'id': id, 'data': {'title': 'old remote'}, 'updated_at': 1, 'deleted': false};
    expect(s.applyRemote(old), false);
    expect(s.get('tasks', id)!['title'], 'local');
    final fresh = {...old, 'data': {'title': 'from phone'}, 'updated_at': DateTime.now().millisecondsSinceEpoch + 5000};
    expect(s.applyRemote(fresh), true);
    expect(s.get('tasks', id)!['title'], 'from phone');
  });
}
