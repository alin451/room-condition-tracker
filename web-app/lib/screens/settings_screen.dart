import 'package:flutter/material.dart';
import '../config/constants.dart';
import '../config/units.dart';
import '../models/user_profile.dart';
import '../services/app_settings.dart';
import '../services/auth_service.dart';

class SettingsScreen extends StatefulWidget {
  /// Null for a visitor who has not signed in.
  final UserProfile? profile;
  final VoidCallback onSignIn;
  const SettingsScreen({
    super.key,
    required this.profile,
    required this.onSignIn,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final AppSettings _settings = AppSettings.instance;
  final Map<String, TextEditingController> _fields = {};
  bool _dirtyThresholds = false;
  bool _saving = false;

  static const _keys = [
    'soundYellow',
    'soundRed',
    'lightRedLow',
    'lightYellowLow',
    'lightYellowHigh',
    'lightRedHigh',
    'tempRedLow',
    'tempYellowLow',
    'tempYellowHigh',
    'tempRedHigh',
    'humidityRedLow',
    'humidityYellowLow',
    'humidityYellowHigh',
    'humidityRedHigh',
  ];

  @override
  void initState() {
    super.initState();
    for (final k in _keys) {
      _fields[k] = TextEditingController();
    }
    _loadThresholds(_settings.thresholds.value);
    _settings.thresholds.addListener(_onThresholdsChanged);
  }

  @override
  void dispose() {
    _settings.thresholds.removeListener(_onThresholdsChanged);
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  // If the cloud values arrive (or change) and the user is not mid-edit,
  // refresh the boxes.
  void _onThresholdsChanged() {
    if (!_dirtyThresholds && mounted) {
      setState(() => _loadThresholds(_settings.thresholds.value));
    }
  }

  void _loadThresholds(ThresholdConfig cfg) {
    final m = cfg.toMap();
    for (final k in _keys) {
      _fields[k]!.text = compactNumber((m[k] as num).toDouble());
    }
  }

  ThresholdConfig? _parseThresholds() {
    final values = <String, double>{};
    for (final k in _keys) {
      final v = double.tryParse(_fields[k]!.text.trim());
      if (v == null) return null;
      values[k] = v;
    }
    return ThresholdConfig.fromMap(values);
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String _saveError(Object e) {
    if (e.toString().contains('permission-denied')) {
      return 'Only staff can change these settings.';
    }
    return 'Could not save. Check your connection and try again.';
  }

  Future<void> _saveThresholds() async {
    final profile = widget.profile;
    if (profile == null) return;
    final cfg = _parseThresholds();
    if (cfg == null) {
      _toast('Enter a number in every threshold box.');
      return;
    }
    final problem = cfg.validate();
    if (problem != null) {
      _toast(problem);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await _settings.saveThresholds(cfg, profile.uid);
      _dirtyThresholds = false;
      messenger.showSnackBar(
          const SnackBar(content: Text('Thresholds saved.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_saveError(e))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _resetThresholds() {
    setState(() {
      _loadThresholds(ThresholdConfig.defaults);
      _dirtyThresholds = true;
    });
    _toast('Default values loaded. Press Save to apply them.');
  }

  Widget _numField(String key, String label, bool enabled) {
    return SizedBox(
      width: 200,
      child: TextField(
        controller: _fields[key],
        enabled: enabled,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: (_) => _dirtyThresholds = true,
      ),
    );
  }

  Widget _accountCard(ThemeData theme) {
    final p = widget.profile;
    if (p == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(child: Icon(Icons.person_outline)),
                title: Text('Not signed in'),
                subtitle: Text('Anyone can view the dashboard and history. '
                    'Staff sign in to change thresholds and use the team '
                    'board.'),
              ),
              FilledButton.icon(
                onPressed: widget.onSignIn,
                icon: const Icon(Icons.login),
                label: const Text('Staff sign in'),
              ),
            ],
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(p.displayName),
              subtitle: Text(p.email),
              trailing: Chip(label: Text(p.isStaff ? 'Staff' : 'Viewer')),
            ),
            if (!p.isStaff)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'You can view everything, but only staff can change '
                  'thresholds.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            OutlinedButton.icon(
              onPressed: () => AuthService.instance.signOut(),
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _displayCard() {
    return Card(
      child: ValueListenableBuilder<bool>(
        valueListenable: _settings.celsius,
        builder: (context, celsius, _) => SwitchListTile(
          title: const Text('Show temperature in °C'),
          subtitle: const Text('Only changes what you see on this device.'),
          value: celsius,
          onChanged: (v) => _settings.celsius.value = v,
        ),
      ),
    );
  }

  Widget _thresholdCard(ThemeData theme, bool isStaff) {
    final heading = theme.textTheme.titleSmall;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Alert thresholds', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Red means an alert is raised. Yellow means conditions could be '
              'improved. Temperatures here are always in °F; humidity is in %.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Text('Sound', style: heading),
            const SizedBox(height: 8),
            Wrap(spacing: 12, runSpacing: 12, children: [
              _numField('soundYellow', 'Yellow from (dB)', isStaff),
              _numField('soundRed', 'Red above (dB)', isStaff),
            ]),
            const SizedBox(height: 16),
            Text('Light', style: heading),
            const SizedBox(height: 8),
            Wrap(spacing: 12, runSpacing: 12, children: [
              _numField('lightRedLow', 'Red below (lux)', isStaff),
              _numField('lightYellowLow', 'Yellow below (lux)', isStaff),
              _numField('lightYellowHigh', 'Yellow above (lux)', isStaff),
              _numField('lightRedHigh', 'Red above (lux)', isStaff),
            ]),
            const SizedBox(height: 16),
            Text('Temperature', style: heading),
            const SizedBox(height: 8),
            Wrap(spacing: 12, runSpacing: 12, children: [
              _numField('tempRedLow', 'Red below (°F)', isStaff),
              _numField('tempYellowLow', 'Yellow below (°F)', isStaff),
              _numField('tempYellowHigh', 'Yellow above (°F)', isStaff),
              _numField('tempRedHigh', 'Red above (°F)', isStaff),
            ]),
            const SizedBox(height: 16),
            Text('Humidity', style: heading),
            const SizedBox(height: 8),
            Wrap(spacing: 12, runSpacing: 12, children: [
              _numField('humidityRedLow', 'Red below (%)', isStaff),
              _numField('humidityYellowLow', 'Yellow below (%)', isStaff),
              _numField('humidityYellowHigh', 'Yellow above (%)', isStaff),
              _numField('humidityRedHigh', 'Red above (%)', isStaff),
            ]),
            const SizedBox(height: 20),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton(
                  onPressed: (isStaff && !_saving) ? _saveThresholds : null,
                  child: const Text('Save thresholds'),
                ),
                OutlinedButton(
                  onPressed: isStaff ? _resetThresholds : null,
                  child: const Text('Reset to defaults'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isStaff = widget.profile?.isStaff ?? false;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            _accountCard(theme),
            const SizedBox(height: 16),
            _displayCard(),
            const SizedBox(height: 16),
            _thresholdCard(theme, isStaff),
          ],
        ),
      ),
    );
  }
}
