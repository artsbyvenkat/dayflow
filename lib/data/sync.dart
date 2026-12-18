import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'store.dart';

enum SyncState { offline, signedOut, syncing, live, error }

/// Live sync between devices through the user's own Supabase project.
///
/// Table `docs` (see supabase/schema.sql) holds one row per record with row
/// level security, so each account only ever sees its own rows.
class SyncService extends ChangeNotifier {
  SyncService(this.store);

  final Store store;
  SyncState state = SyncState.offline;
  String message = 'Offline only';
  DateTime? lastSync;
  RealtimeChannel? _channel;
  Timer? _debounce, _periodic;
  bool _pushing = false;

  SupabaseClient? get _sb => _ready ? Supabase.instance.client : null;
  bool _ready = false;

  String? get url => store.meta('sb_url');
  String? get email => _sb?.auth.currentUser?.email;
  bool get configured => url != null && store.meta('sb_key') != null;

  Future<void> start() async {
    final u = store.meta('sb_url'), k = store.meta('sb_key');
    if (u == null || k == null) {
      _set(SyncState.offline, 'Offline only. Add your Supabase project in Settings to sync devices.');
      return;
    }
    try {
      if (!_ready) {
        await Supabase.initialize(url: u, publishableKey: k);
        _ready = true;
        _sb!.auth.onAuthStateChange.listen((_) => _afterAuth());
      }
      await _afterAuth();
    } catch (e) {
      _set(SyncState.error, 'Could not reach Supabase: $e');
    }
  }

  Future<void> configure(String url, String anonKey) async {
    store.setMeta('sb_url', url.trim());
    store.setMeta('sb_key', anonKey.trim());
    if (_ready) {
      _set(SyncState.signedOut, 'Restart DAYFLOW to use the new project.');
      return;
    }
    await start();
  }

  Future<String?> signIn(String email, String password, {bool create = false}) async {
    final sb = _sb;
    if (sb == null) return 'Add your Supabase project first.';
    try {
      if (create) {
        final r = await sb.auth.signUp(email: email, password: password);
        if (r.session == null) return 'Check your email to confirm the account, then sign in.';
      } else {
        await sb.auth.signInWithPassword(email: email, password: password);
      }
      return null;
    } on AuthException catch (e) {
      return e.message;
    }
  }

  Future<void> signOut() async {
    await _sb?.auth.signOut();
  }

  Future<void> _afterAuth() async {
    final sb = _sb;
    if (sb == null) return;
    if (sb.auth.currentUser == null) {
      _channel?.unsubscribe();
      _channel = null;
      _periodic?.cancel();
      store.onLocalChange = null;
      _set(SyncState.signedOut, 'Sign in to sync your phone and PC.');
      return;
    }
    store.onLocalChange = () {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 800), push);
    };
    await syncNow();
    _subscribe();
    _periodic?.cancel();
    _periodic = Timer.periodic(const Duration(minutes: 2), (_) => syncNow());
  }

  void _subscribe() {
    final sb = _sb!;
    final uid = sb.auth.currentUser!.id;
    _channel?.unsubscribe();
    _channel = sb
        .channel('docs-$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'docs',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'user_id', value: uid),
          callback: (payload) {
            final r = payload.newRecord;
            if (r.isNotEmpty && store.applyRemote(r)) store.notifyRemote();
          },
        )
        .subscribe((status, [err]) {
      if (status == RealtimeSubscribeStatus.subscribed) {
        _set(SyncState.live, 'Live sync on');
      }
    });
  }

  Future<void> syncNow() async {
    if (_sb?.auth.currentUser == null) return;
    _set(SyncState.syncing, 'Syncing…');
    try {
      await push();
      await pull();
      lastSync = DateTime.now();
      _set(SyncState.live, 'Live sync on');
    } catch (e) {
      _set(SyncState.error, 'Sync failed, will retry: $e');
    }
  }

  Future<void> push() async {
    final sb = _sb;
    if (sb?.auth.currentUser == null || _pushing) return;
    _pushing = true;
    try {
      final uid = sb!.auth.currentUser!.id;
      final rows = [for (final r in store.dirtyRows()) {...r, 'user_id': uid}];
      for (var i = 0; i < rows.length; i += 200) {
        final chunk = rows.sublist(i, i + 200 > rows.length ? rows.length : i + 200);
        await sb.from('docs').upsert(chunk, onConflict: 'user_id,col,id');
        store.markClean(chunk);
      }
    } finally {
      _pushing = false;
    }
  }

  Future<void> pull() async {
    final sb = _sb!;
    final since = int.tryParse(store.meta('pulled') ?? '0') ?? 0;
    var maxT = since, changed = false, from = 0;
    while (true) {
      final rows = await sb.from('docs').select().gt('updated_at', since).order('updated_at').range(from, from + 999);
      for (final r in rows) {
        if (store.applyRemote(r)) changed = true;
        final t = (r['updated_at'] as num).toInt();
        if (t > maxT) maxT = t;
      }
      if (rows.length < 1000) break;
      from += 1000;
    }
    store.setMeta('pulled', '$maxT');
    if (changed) store.notifyRemote();
  }

  void _set(SyncState s, String m) {
    state = s;
    message = m;
    notifyListeners();
  }
}
