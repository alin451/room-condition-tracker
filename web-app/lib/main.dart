import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'models/team_message.dart';
import 'models/user_profile.dart';
import 'screens/dashboard_screen.dart';
import 'screens/history_screen.dart';
import 'screens/login_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/team_screen.dart';
import 'services/app_settings.dart';
import 'services/auth_service.dart';
import 'services/firestore_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Thresholds are public, so visitors and staff see the same colors.
  // Re-subscribe whenever someone signs in or out.
  AuthService.instance.authChanges.listen((_) => AppSettings.instance.start());
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Classroom Monitor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.teal,
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      themeMode: ThemeMode.system,
      home: const AuthGate(),
    );
  }
}

/// Opens straight into the app. Visitors can see the dashboard and history
/// without an account; staff sign in for settings and the team board.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final Stream<User?> _auth = AuthService.instance.authChanges;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _auth,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        final user = snap.data;
        return HomeShell(key: ValueKey(user?.uid ?? 'guest'), user: user);
      },
    );
  }
}

class HomeShell extends StatefulWidget {
  /// The signed-in person, or null for a visitor.
  final User? user;
  const HomeShell({super.key, required this.user});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _teamIndex = 2;
  static const _titles = [
    'Live Dashboard',
    'History',
    'Team',
    'Settings',
  ];

  int _index = 0;
  Stream<UserProfile>? _profile;
  Stream<List<TeamMessage>>? _messages;

  @override
  void initState() {
    super.initState();
    final user = widget.user;
    if (user != null) {
      _profile = AuthService.instance.profileStream(user.uid);
      _messages = FirestoreService.instance.messagesStream();
      _ensureProfile();
    }
  }

  Future<void> _ensureProfile() async {
    try {
      await AuthService.instance.ensureProfile();
    } catch (_) {
      // Not fatal - the app still works without the profile document.
    }
  }

  void _openSignIn() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
    );
  }

  /// Notices for me that I have not looked at yet.
  int _unread(UserProfile p, List<TeamMessage> msgs) {
    final seen = p.lastSeenMessages;
    var count = 0;
    for (final m in msgs) {
      if (m.fromUid == p.uid) continue;
      if (!(m.isForEveryone || m.to == p.uid)) continue;
      final t = m.createdAt ?? DateTime.now();
      if (seen == null || t.isAfter(seen)) count++;
    }
    return count;
  }

  /// [profile] is null for a visitor who has not signed in.
  Widget _page(int i, UserProfile? profile) {
    switch (i) {
      case 0:
        return DashboardScreen(signedIn: profile != null);
      case 1:
        return const HistoryScreen();
      case 2:
        if (profile == null) {
          return _SignInPrompt(
            text: 'Sign in to see the team board and send notices.',
            onSignIn: _openSignIn,
          );
        }
        return TeamScreen(profile: profile);
      default:
        return SettingsScreen(profile: profile, onSignIn: _openSignIn);
    }
  }

  Widget _teamIcon(IconData icon, int unread) {
    final show = unread > 0 && _index != _teamIndex;
    return Badge(
      isLabelVisible: show,
      label: Text(unread > 99 ? '99+' : '$unread'),
      child: Icon(icon),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final profileStream = _profile;
    if (user == null || profileStream == null) {
      return _scaffold(context, null, 0);
    }
    return StreamBuilder<UserProfile>(
      stream: profileStream,
      builder: (context, pSnap) {
        final profile = pSnap.data ?? UserProfile.fromAuthUser(user);
        return StreamBuilder<List<TeamMessage>>(
          stream: _messages,
          builder: (context, mSnap) {
            final unread =
                _unread(profile, mSnap.data ?? const <TeamMessage>[]);
            return _scaffold(context, profile, unread);
          },
        );
      },
    );
  }

  PreferredSizeWidget _appBar(UserProfile? profile) {
    return AppBar(
      title: Text(_titles[_index]),
      actions: [
        if (profile == null)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              onPressed: _openSignIn,
              icon: const Icon(Icons.login),
              label: const Text('Staff sign in'),
            ),
          ),
      ],
    );
  }

  Widget _scaffold(BuildContext context, UserProfile? profile, int unread) {
    final wide = MediaQuery.of(context).size.width >= 800;
    final body = _page(_index, profile);

    if (wide) {
      return Scaffold(
        appBar: _appBar(profile),
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _index,
              labelType: NavigationRailLabelType.all,
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: [
                const NavigationRailDestination(
                    icon: Icon(Icons.dashboard_outlined),
                    selectedIcon: Icon(Icons.dashboard),
                    label: Text('Dashboard')),
                const NavigationRailDestination(
                    icon: Icon(Icons.history), label: Text('History')),
                NavigationRailDestination(
                    icon: _teamIcon(Icons.groups_outlined, unread),
                    selectedIcon: _teamIcon(Icons.groups, unread),
                    label: const Text('Team')),
                const NavigationRailDestination(
                    icon: Icon(Icons.settings_outlined),
                    selectedIcon: Icon(Icons.settings),
                    label: Text('Settings')),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: _appBar(profile),
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          const NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Dashboard'),
          const NavigationDestination(
              icon: Icon(Icons.history), label: 'History'),
          NavigationDestination(
              icon: _teamIcon(Icons.groups_outlined, unread),
              selectedIcon: _teamIcon(Icons.groups, unread),
              label: 'Team'),
          const NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings),
              label: 'Settings'),
        ],
      ),
    );
  }
}

/// Shown to visitors on pages that need an account.
class _SignInPrompt extends StatelessWidget {
  final String text;
  final VoidCallback onSignIn;

  const _SignInPrompt({required this.text, required this.onSignIn});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_outline,
                size: 40, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onSignIn,
              icon: const Icon(Icons.login),
              label: const Text('Staff sign in'),
            ),
          ],
        ),
      ),
    );
  }
}
