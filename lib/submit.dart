import 'dart:async';
import 'package:flutter/material.dart';
import 'toyo.dart';
import 'main.dart' show WebLink, TitleLine, describeFailure;

class SubmitLinks extends StatefulWidget {
  final Toyo api;
  final VoidCallback login, onAccount;
  const SubmitLinks({
    super.key,
    required this.api,
    required this.login,
    required this.onAccount,
  });
  @override
  State<SubmitLinks> createState() => _SubmitLinksState();
}

class _SubmitLinksState extends State<SubmitLinks> {
  final links = TextEditingController(),
      notes = TextEditingController(),
      email = TextEditingController();
  bool accepted = false, busy = false, delegate = false;
  String? error, version;
  Submission? attempt;
  Toyo get api => widget.api;
  @override
  void initState() {
    super.initState();
    if (!api.signedIn) terms();
  }

  @override
  void didUpdateWidget(SubmitLinks oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (lastOwner != api.identity) {
      if (wasMember) {
        links.clear();
        email.clear();
        notes.clear();
      }
      attempt = null;
      delegate = false;
      accepted = false;
      error = null;
      if (!api.signedIn) terms();
    }
  }

  String? lastOwner;
  bool wasMember = false;
  @override
  void dispose() {
    links.dispose();
    notes.dispose();
    email.dispose();
    super.dispose();
  }

  Future<void> terms() async {
    try {
      final data = await api.request('terms');
      if (mounted) setState(() => version = data['version']);
    } catch (e) {
      if (mounted) setState(() => error = describeFailure(e));
    }
  }

  Future<void> send() async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    final owner = api.identity;
    try {
      final rows = Submission.parse(links.text);
      if (!api.signedIn && (!accepted || version == null)) {
        throw Problem('Review and accept the terms before sending.');
      }
      if (delegate &&
          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.text.trim())) {
        throw Problem('Enter a valid recipient email.');
      }
      final payload = Submission(
        rows,
        notes.text.trim(),
        delegate ? email.text.trim() : null,
      );
      if (attempt?.urls.join('\n') != rows.join('\n') ||
          attempt?.notes != payload.notes ||
          attempt?.recipient != payload.recipient) {
        attempt = payload;
      }
      final body = attempt!.body(
        owner,
        termsVersion: api.signedIn ? null : version,
      );
      final response = await api.request('submissions', body: body);
      if (!mounted || api.identity != owner) return;
      await api.remember(response['requestKey']);
      attempt = null;
      links.clear();
      notes.clear();
      email.clear();
      delegate = false;
      if (mounted && owner == api.identity) showReceipt(response);
    } catch (e) {
      if (!mounted || owner != api.identity) return;
      if (e is Problem && e.status == 403 && !api.signedIn) {
        accepted = false;
        version = null;
        unawaited(terms());
      }
      setState(() => error = describeFailure(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void showReceipt([Data? initial]) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Receipt(api: api, id: api.receipt!, initial: initial),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    lastOwner = api.identity;
    wasMember = api.signedIn;
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        const TitleLine('Submit links'),
        const SizedBox(height: 8),
        Text(
          api.signedIn
              ? 'Credit goes to your TOYO account unless you choose someone else.'
              : 'Submit as a guest. The first account you sign in to will receive your eligible credit and receipts.',
          style: TextStyle(color: colors.onSurfaceVariant, height: 1.4),
        ),
        const SizedBox(height: 22),
        const Text(
          'Card or store links',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: links,
          enabled: !busy,
          minLines: 4,
          maxLines: 8,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: TextInputType.multiline,
          smartQuotesType: SmartQuotesType.disabled,
          smartDashesType: SmartDashesType.disabled,
          decoration: const InputDecoration(
            hintText: 'Paste one URL per line\nhttps://yoto.io/…',
            helperText: 'Up to 50 links • Keep the full URL intact',
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: notes,
          enableSuggestions: false,
          autocorrect: false,
          enabled: !busy,
          minLines: 1,
          maxLines: 4,
          maxLength: 4000,
          decoration: const InputDecoration(
            labelText: 'Notes (optional)',
            counterText: '',
          ),
        ),
        if (api.signedIn) ...[
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Credit someone else'),
            value: delegate,
            onChanged: busy ? null : (v) => setState(() => delegate = v!),
          ),
          if (delegate)
            TextField(
              controller: email,
              enabled: !busy,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Recipient email'),
            ),
        ],
        const SizedBox(height: 14),
        const Text(
          'A working MYO share link can list a playlist in the public Catalog. Creator privacy choices still apply. Only send links you have permission to share.',
          style: TextStyle(fontSize: 13, height: 1.4),
        ),
        if (!api.signedIn) ...[
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: accepted,
            onChanged: busy || version == null
                ? null
                : (v) => setState(() => accepted = v!),
            title: const Text(
              'I’m 18 or older, accept the Terms of Use and have permission to share these links.',
              style: TextStyle(fontSize: 14),
            ),
          ),
          if (version == null)
            TextButton(
              onPressed: terms,
              child: const Text('Load current terms'),
            ),
        ],
        const Wrap(
          children: [
            WebLink('Terms of Use', '/terms'),
            WebLink('Privacy', '/privacy'),
          ],
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(error!, style: TextStyle(color: colors.error)),
          ),
        FilledButton.icon(
          onPressed: busy ? null : send,
          icon: const Icon(Icons.send_rounded),
          label: Text(busy ? 'Sending…' : 'Submit links'),
        ),
        if (api.receipt != null)
          TextButton(
            onPressed: busy ? null : () => showReceipt(),
            child: const Text('Open latest receipt'),
          ),
        if (!api.signedIn)
          TextButton(
            onPressed: busy ? null : widget.login,
            child: const Text('Sign in or create an account'),
          ),
      ],
    );
  }
}

class Receipt extends StatefulWidget {
  final Toyo api;
  final String id;
  final Data? initial;
  const Receipt({super.key, required this.api, required this.id, this.initial});
  @override
  State<Receipt> createState() => _ReceiptState();
}

class _ReceiptState extends State<Receipt> {
  Timer? timer;
  Data? data;
  String? error;
  bool busy = false;
  int delay = 2;
  @override
  void initState() {
    super.initState();
    data = widget.initial;
    refresh();
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> refresh([Data? action]) async {
    if (busy) return;
    timer?.cancel();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api.request(
        'submissions/${widget.id}${action == null ? '' : '/actions'}',
        body: action,
      );
      if (!mounted) return;
      data = result;
      if ((result['results'] as List).any(
        (r) =>
            const {'queued', 'processing', 'verifying'}.contains(r['status']),
      )) {
        timer = Timer(Duration(seconds: delay), refresh);
        delay = (delay * 2).clamp(2, 30);
      }
    } catch (e) {
      if (mounted) error = describeFailure(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget item(Data r) {
    final action = r['action'];
    final connections = (widget.api.account?['connections'] as List? ?? [])
        .where((x) => x['provider'] == 'yoto');
    Widget choice(String label, String next, [Data fields = const {}]) =>
        OutlinedButton(
          onPressed: busy
              ? null
              : () =>
                    refresh({'action': next, 'number': r['number'], ...fields}),
          child: Text(label),
        );
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Link ${r['number']}   ·   ${r['status'].toString().replaceAll('_', ' ')}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
            if (r['cardId'] != null) Text('Card ${r['cardId']}'),
            if (r['message'] != null) Text(r['message']),
            if (r['points'] != null)
              Text(
                '${r['points']} points${widget.api.signedIn ? '' : ' pending sign-in'}',
              ),
            if (r['archiveStatus'] != null)
              Text('Archive: ${r['archiveStatus']}'),
            if (action == 'select_connection') ...[
              for (final c in connections)
                choice(
                  c['nickname'] ?? c['display_name'] ?? 'Yoto account',
                  'select_connection',
                  {'connectionId': c['id']},
                ),
              choice('Skip account', 'skip_connection'),
            ],
            if (action == 'set_claim_preference') ...[
              choice('Allow this recovery', 'set_claim_preference', {
                'yotoClaimPreference': 'yes',
              }),
              choice('Skip this addition', 'set_claim_preference', {
                'yotoClaimPreference': 'no',
              }),
            ],
            if (action == 'reconnect_yoto') ...[
              WebLink(
                'Reconnect on TOYO',
                r['connectionUrl'] ?? '/profile#yoto',
              ),
              choice('Continue without adding', 'skip_claim'),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Submission receipt'),
      actions: [
        IconButton(
          onPressed: busy ? null : refresh,
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh receipt',
        ),
      ],
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (busy) const LinearProgressIndicator(),
          if (error != null) Text(error!),
          if (!widget.api.signedIn)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text('Guest receipt • Sign in to claim eligible points.'),
            ),
          for (final result in data?['results'] ?? []) item(result),
        ],
      ),
    ),
  );
}
