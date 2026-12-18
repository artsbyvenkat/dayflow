import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/sync.dart';
import 'theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.app});
  final AppState app;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final url = TextEditingController(), key = TextEditingController(), email = TextEditingController(), pass = TextEditingController();
  String? msg;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    url.text = widget.app.store.meta('sb_url') ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.app.sync;
    return ListView(padding: const EdgeInsets.all(24), children: [
      const H2('Settings'),
      Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Sync between phone and PC', style: TextStyle(fontSize: 18)),
        const SizedBox(height: 6),
        Text(s.message, style: TextStyle(color: s.state == SyncState.live ? DF.acc : s.state == SyncState.error ? DF.warn : DF.mute)),
        const SizedBox(height: 14),
        if (!s.configured || s.state == SyncState.error) ...[
          const Text('Your data syncs through your own Supabase project. In Supabase, open Project Settings → API keys and copy the Project URL and the publishable key.',
              style: TextStyle(color: DF.mute)),
          const SizedBox(height: 10),
          TextField(controller: url, decoration: const InputDecoration(labelText: 'Project URL (https://….supabase.co)')),
          const SizedBox(height: 8),
          TextField(controller: key, decoration: const InputDecoration(labelText: 'Publishable key')),
          const SizedBox(height: 10),
          FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (!url.text.trim().startsWith('https://') || key.text.trim().isEmpty) {
                        setState(() => msg = 'Enter the https Project URL and the key.');
                        return;
                      }
                      setState(() => busy = true);
                      await s.configure(url.text, key.text);
                      setState(() => busy = false);
                    },
              child: const Text('Save project')),
        ] else if (s.state == SyncState.signedOut) ...[
          TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
          const SizedBox(height: 8),
          TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            FilledButton(onPressed: busy ? null : () => _auth(false), child: const Text('Sign in')),
            OutlinedButton(onPressed: busy ? null : () => _auth(true), child: const Text('Create account')),
          ]),
          const SizedBox(height: 6),
          const Text('Use the same account on your phone and your PC.', style: TextStyle(color: DF.mute)),
        ] else ...[
          Text('Signed in as ${s.email ?? ''}'),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            OutlinedButton(onPressed: s.syncNow, child: const Text('Sync now')),
            TextButton(onPressed: s.signOut, child: const Text('Sign out')),
          ]),
        ],
        if (msg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(msg!, style: const TextStyle(color: DF.warn))),
      ])),
      const SizedBox(height: 16),
      Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Your data', style: TextStyle(fontSize: 18)),
        const SizedBox(height: 6),
        const Text('Everything is stored on this device first and works offline. Copy a full backup as JSON.', style: TextStyle(color: DF.mute)),
        const SizedBox(height: 10),
        OutlinedButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: const JsonEncoder.withIndent(' ').convert(widget.app.store.exportAll())));
              if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied your data')));
            },
            child: const Text('Copy data')),
      ])),
      const SizedBox(height: 16),
      const Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Privacy', style: TextStyle(fontSize: 18)),
        SizedBox(height: 6),
        Text('DAYFLOW records app names and durations, never keystrokes, screenshots, clipboard or typed text.', style: TextStyle(color: DF.mute)),
      ])),
    ]);
  }

  Future<void> _auth(bool create) async {
    setState(() {
      busy = true;
      msg = null;
    });
    final r = await widget.app.sync.signIn(email.text.trim(), pass.text, create: create);
    setState(() {
      busy = false;
      msg = r;
    });
  }
}
