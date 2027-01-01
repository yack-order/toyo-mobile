import 'package:flutter/material.dart';
import 'main.dart' show WebLink, TitleLine, describeFailure;
import 'toyo.dart';

class Profile extends StatefulWidget {
  const Profile({
    super.key,
    required this.api,
    required this.logout,
    required this.updated,
  });
  final Toyo api;
  final VoidCallback logout, updated;
  @override
  State<Profile> createState() => _ProfileState();
}

class _ProfileState extends State<Profile> {
  final name = TextEditingController(), zone = TextEditingController();
  Data prefs = {};
  bool saving = false;
  String? error;
  @override
  void dispose() {
    name.dispose();
    zone.dispose();
    super.dispose();
  }

  void readAccount() {
    final data = widget.api.account!;
    name.text = data['user']['name'] ?? '';
    prefs = Map.of(data['preferences'] as Data);
    zone.text = prefs['timezone'] == 'auto' ? '' : prefs['timezone'];
  }

  Future<void> save() async {
    if (saving) return;
    if (name.text.trim().isEmpty) {
      setState(() => error = 'Enter a display name.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.api.save(name.text.trim(), {
        ...prefs,
        'timezone': zone.text.trim().isEmpty ? 'auto' : zone.text.trim(),
      });
      if (!mounted) return;
      readAccount();
      widget.updated();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile saved to TOYO.')));
    } catch (e) {
      if (mounted) setState(() => error = describeFailure(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget select(String key, String title, Map<String, String> choices) {
    final selected = prefs[key] as String;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DropdownButtonFormField<String>(
        initialValue: selected,
        isExpanded: true,
        decoration: InputDecoration(labelText: title),
        items: {selected: selected, ...choices}.entries
            .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
            .toList(),
        onChanged: (v) => setState(() => prefs[key] = v),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.api.account;
    if (a == null) {
      return Align(
        alignment: Alignment.topCenter,
        child: TextButton(
          onPressed: widget.logout,
          child: const Text('Sign out'),
        ),
      );
    }
    if (prefs.isEmpty) readAccount();
    final providers = (a['connections'] as List)
        .map((c) => c['provider'])
        .join(', ');
    final balance = a['credits']?['points_balance'] ?? 0;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const TitleLine('Your account'),
        const SizedBox(height: 12),
        Text(
          a['user']['email'] ?? 'Sign-in email unavailable',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text(
          '$balance points  ·  ${a['user']['role']}  ·  ${a['credits']?['archive_access_granted'] == 1 ? 'Archive access' : 'Standard access'}',
        ),
        Text('Connected: ${providers.isEmpty ? 'None' : providers}'),
        const SizedBox(height: 22),
        AbsorbPointer(
          absorbing: saving,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: name,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'Display name'),
              ),
              select('theme', 'Appearance', {
                'system': 'Use device setting',
                'light': 'Light',
                'dark': 'Dark',
              }),
              select(
                'themeFamily',
                'Website theme',
                Map<String, String>.from(a['themes']),
              ),
              TextField(
                controller: zone,
                decoration: const InputDecoration(
                  labelText: 'Time zone',
                  hintText: 'America/New_York',
                  helperText: 'Leave blank for automatic time zone.',
                ),
              ),
              const SizedBox(height: 16),
              select('dateFormat', 'Date format', {
                'auto': 'Automatic',
                'dmy': 'Day / month / year',
                'mdy': 'Month / day / year',
                'iso': 'Year-month-day',
              }),
              select('yotoClaimPreference', 'Playlist recovery', {
                'unset': 'Ask me',
                'yes': 'Allow when needed',
                'no': 'Never allow',
              }),
              const Text(
                'Recovery can add a card to your Yoto library. Mobile submissions ask before adding a card.',
              ),
              const SizedBox(height: 15),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              FilledButton(
                onPressed: saving ? null : save,
                child: Text(saving ? 'Saving…' : 'Save changes'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const WebLink('Email, connections and devices', '/profile'),
        const WebLink('Request account deletion', '/privacy/delete'),
        const Wrap(
          children: [
            WebLink('Privacy', '/privacy'),
            WebLink('Terms', '/terms'),
          ],
        ),
        OutlinedButton(
          onPressed: saving ? null : widget.logout,
          child: const Text('Sign out'),
        ),
      ],
    );
  }
}
