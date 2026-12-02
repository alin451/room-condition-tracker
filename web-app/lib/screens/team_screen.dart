import 'package:flutter/material.dart';
import '../config/constants.dart';
import '../models/parse_utils.dart';
import '../models/team_message.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';

/// Team board: see who is on the team and post notices (FR3).
class TeamScreen extends StatefulWidget {
  final UserProfile profile;
  const TeamScreen({super.key, required this.profile});

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  late final Stream<List<TeamMessage>> _messages =
      FirestoreService.instance.messagesStream();
  late final Stream<List<UserProfile>> _members =
      AuthService.instance.membersStream();
  final TextEditingController _text = TextEditingController();
  String _to = 'all';
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    AuthService.instance.markMessagesSeen(widget.profile.uid);
  }

  @override
  void dispose() {
    // Leaving the tab counts as having read everything.
    AuthService.instance.markMessagesSeen(widget.profile.uid);
    _text.dispose();
    super.dispose();
  }

  Future<void> _send(List<UserProfile> members) async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    var toName = 'Everyone';
    if (_to != 'all') {
      for (final m in members) {
        if (m.uid == _to) toName = m.displayName;
      }
    }
    setState(() => _sending = true);
    try {
      await FirestoreService.instance
          .sendMessage(text: text, to: _to, toName: toName);
      if (mounted) _text.clear();
    } catch (_) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Could not send the message.')));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _membersCard(ThemeData theme, List<UserProfile> members) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Team (${members.length})', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in members)
                  Chip(
                    avatar: CircleAvatar(
                      child: Text(m.displayName.isEmpty
                          ? '?'
                          : m.displayName[0].toUpperCase()),
                    ),
                    label: Text(m.displayName +
                        (m.uid == widget.profile.uid ? ' (you)' : '') +
                        (m.isStaff ? ' - staff' : '')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _composeCard(ThemeData theme, List<UserProfile> members) {
    final others =
        members.where((m) => m.uid != widget.profile.uid).toList();
    final value =
        (_to == 'all' || others.any((m) => m.uid == _to)) ? _to : 'all';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Send a notice', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('To:'),
                const SizedBox(width: 12),
                DropdownButton<String>(
                  value: value,
                  items: [
                    const DropdownMenuItem(
                        value: 'all', child: Text('Everyone')),
                    for (final m in others)
                      DropdownMenuItem(
                          value: m.uid, child: Text(m.displayName)),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _to = v);
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _text,
              minLines: 1,
              maxLines: 4,
              maxLength: 500,
              decoration: const InputDecoration(
                hintText: 'Write a notice...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: _sending ? null : () => _send(members),
                icon: const Icon(Icons.send),
                label: const Text('Send'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _feed(ThemeData theme) {
    return StreamBuilder<List<TeamMessage>>(
      stream: _messages,
      builder: (context, snap) {
        if (snap.hasError) {
          return Text('Could not load notices: ${snap.error}');
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final msgs = snap.data!;
        if (msgs.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Text('No notices yet.'),
          );
        }
        return Column(
          children: [
            for (final m in msgs)
              Card(
                color: m.isAlert ? Level.red.color.withValues(alpha: 0.10) : null,
                child: ListTile(
                  leading: Icon(
                    m.isAlert
                        ? Icons.warning_amber_rounded
                        : Icons.chat_bubble_outline,
                    color: m.isAlert ? Level.red.color : null,
                  ),
                  title: Text(m.text),
                  subtitle: Text(
                    '${m.fromName} → ${m.toName}'
                    '${m.createdAt == null ? '' : '  ·  ${formatDateTime(m.createdAt!)}'}',
                  ),
                  trailing: m.to == widget.profile.uid
                      ? const Chip(label: Text('For you'))
                      : null,
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            StreamBuilder<List<UserProfile>>(
              stream: _members,
              builder: (context, snap) {
                final members = snap.data ?? const <UserProfile>[];
                return Column(
                  children: [
                    _membersCard(theme, members),
                    const SizedBox(height: 16),
                    _composeCard(theme, members),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            Text('Notices', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            _feed(theme),
          ],
        ),
      ),
    );
  }
}