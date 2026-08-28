import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/settings_model.dart';
import '../services/bluetooth_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late int _low;
  late int _high;
  late bool _notificationsEnabled;

  @override
  void initState() {
    super.initState();
    final settings = context.read<TankBluetoothService>().settings;
    _low = settings.lowThreshold;
    _high = settings.highThreshold;
    _notificationsEnabled = settings.notificationsEnabled;
  }

  Future<void> _save() async {
    final service = context.read<TankBluetoothService>();
    final updated = SettingsModel(
      lowThreshold: _low,
      highThreshold: _high,
      notificationsEnabled: _notificationsEnabled,
    );
    await service.updateSettings(updated);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Settings saved')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Alert Thresholds', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text('Low level alert: $_low%'),
          Slider(
            value: _low.toDouble(),
            min: 0,
            max: 50,
            divisions: 50,
            label: '$_low%',
            onChanged: (v) => setState(() {
              _low = v.round();
              if (_low >= _high) _high = (_low + 5).clamp(0, 100);
            }),
          ),
          const SizedBox(height: 12),
          Text('Full level alert: $_high%'),
          Slider(
            value: _high.toDouble(),
            min: 50,
            max: 100,
            divisions: 50,
            label: '$_high%',
            onChanged: (v) => setState(() {
              _high = v.round();
              if (_high <= _low) _low = (_high - 5).clamp(0, 100);
            }),
          ),
          const Divider(height: 32),
          SwitchListTile(
            title: const Text('Enable Notifications'),
            subtitle: const Text(
                'Notify once when the tank drops below the low threshold or becomes full'),
            value: _notificationsEnabled,
            onChanged: (v) => setState(() => _notificationsEnabled = v),
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Save Settings'),
          ),
        ],
      ),
    );
  }
}
