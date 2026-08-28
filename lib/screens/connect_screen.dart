import 'package:flutter/material.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:provider/provider.dart';

import '../services/bluetooth_service.dart';
import 'home_screen.dart';

class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key});

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  List<BluetoothDevice> _devices = [];
  bool _loading = false;
  String? _error;
  String? _connectingAddress;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    final service = context.read<TankBluetoothService>();

    setState(() {
      _loading = true;
      _error = null;
    });

    final permitted = await service.requestPermissions();
    if (!permitted) {
      setState(() {
        _loading = false;
        _error =
            'Bluetooth and Location permissions are required to scan for the HC-05 module. '
            'Please grant them from Settings > Apps > Smart Tank Monitor > Permissions.';
      });
      return;
    }

    final enabled = await service.isBluetoothEnabled();
    if (!enabled) {
      await service.requestEnableBluetooth();
    }

    await _refreshDevices();
  }

  Future<void> _refreshDevices() async {
    final service = context.read<TankBluetoothService>();
    setState(() => _loading = true);
    try {
      final devices = await service.getPairedDevices();
      setState(() {
        _devices = devices;
        _loading = false;
        if (devices.isEmpty) {
          _error =
              'No paired devices found. Pair your HC-05 module in Android Bluetooth settings first, then come back and tap refresh.';
        } else {
          _error = null;
        }
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Error loading paired devices: $e';
      });
    }
  }

  Future<void> _connect(BluetoothDevice device) async {
    final service = context.read<TankBluetoothService>();
    setState(() {
      _connectingAddress = device.address;
      _error = null;
    });

    final success = await service.connect(device);

    if (!mounted) return;
    setState(() => _connectingAddress = null);

    if (success) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    } else {
      setState(() {
        _error = service.lastError ?? 'Could not connect to ${device.name}.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Connect Device'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _refreshDevices,
            tooltip: 'Refresh paired devices',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Icon(Icons.water_drop,
                      color: Theme.of(context).colorScheme.primary, size: 28),
                  const SizedBox(width: 8),
                  Text(
                    'Select your HC-05 module',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .errorContainer
                        .withOpacity(0.6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline,
                          color: Theme.of(context).colorScheme.error),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_error!)),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(
                      onRefresh: _refreshDevices,
                      child: _devices.isEmpty
                          ? ListView(
                              children: const [
                                SizedBox(height: 120),
                                Center(
                                    child: Text(
                                        'Pull down to refresh, or pair a device in Android Bluetooth settings.')),
                              ],
                            )
                          : ListView.separated(
                              itemCount: _devices.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final device = _devices[index];
                                final isConnecting =
                                    _connectingAddress == device.address;
                                return ListTile(
                                  leading: const Icon(Icons.bluetooth),
                                  title: Text(device.name ?? 'Unknown device'),
                                  subtitle: Text(device.address),
                                  trailing: isConnecting
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2),
                                        )
                                      : const Icon(Icons.chevron_right),
                                  onTap: isConnecting
                                      ? null
                                      : () => _connect(device),
                                );
                              },
                            ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
