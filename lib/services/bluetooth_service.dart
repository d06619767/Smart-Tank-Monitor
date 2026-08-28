import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/settings_model.dart';
import '../models/tank_data_model.dart';
import 'notification_service.dart';

enum ConnectionStatus { disconnected, connecting, connected }

/// Central place for everything Bluetooth-related:
///  - permission requests
///  - listing paired devices
///  - connecting / disconnecting / auto-reconnecting
///  - buffering raw bytes until a full line is received, then parsing it
///  - broadcasting the latest [TankData] + rolling history to the UI
///  - firing one-shot local notifications on threshold crossings
///
/// Exposed as a ChangeNotifier so screens can use `Consumer`/`context.watch`.
class TankBluetoothService extends ChangeNotifier {
  final FlutterBluetoothSerial _bluetoothPlugin =
      FlutterBluetoothSerial.instance;

  BluetoothConnection? _connection;
  BluetoothDevice? _lastDevice;

  ConnectionStatus _status = ConnectionStatus.disconnected;
  ConnectionStatus get status => _status;

  String? _lastError;
  String? get lastError => _lastError;

  BluetoothDevice? get lastDevice => _lastDevice;

  TankData _current = TankData.empty();
  TankData get current => _current;

  static const int maxHistory = 30;
  final List<TankData> _history = [];
  List<TankData> get history => List.unmodifiable(_history);

  SettingsModel settings = SettingsModel();

  Timer? _reconnectTimer;
  final StringBuffer _lineBuffer = StringBuffer();

  // Ensures low/full alerts fire only once per state change, not on every
  // 1-second reading while the condition remains true.
  bool _lowAlertActive = false;
  bool _fullAlertActive = false;

  Future<void> loadSettings() async {
    settings = await SettingsModel.load();
    notifyListeners();
  }

  Future<void> updateSettings(SettingsModel newSettings) async {
    settings = newSettings;
    await settings.save();
    notifyListeners();
  }

  /// Requests the runtime permissions required for Bluetooth Classic on
  /// Android. BLUETOOTH_SCAN/BLUETOOTH_CONNECT are the Android 12+
  /// permissions; ACCESS_FINE_LOCATION is still required on Android 11
  /// and below for Bluetooth device discovery.
  Future<bool> requestPermissions() async {
    final statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();

    final allGranted =
        statuses.values.every((s) => s.isGranted || s.isLimited);

    if (!allGranted) {
      _lastError = 'Bluetooth/Location permission was denied.';
      notifyListeners();
    }
    return allGranted;
  }

  Future<bool> isBluetoothEnabled() async {
    return await _bluetoothPlugin.isEnabled ?? false;
  }

  Future<void> requestEnableBluetooth() async {
    await _bluetoothPlugin.requestEnable();
  }

  Future<List<BluetoothDevice>> getPairedDevices() async {
    try {
      return await _bluetoothPlugin.getBondedDevices();
    } catch (e) {
      _lastError = 'Could not list paired devices: $e';
      notifyListeners();
      return [];
    }
  }

  Future<bool> connect(BluetoothDevice device) async {
    _lastDevice = device;
    _status = ConnectionStatus.connecting;
    _lastError = null;
    notifyListeners();

    try {
      final connection = await BluetoothConnection.toAddress(device.address)
          .timeout(const Duration(seconds: 12));

      _connection = connection;
      _status = ConnectionStatus.connected;
      _cancelReconnectTimer();
      notifyListeners();

      connection.input?.listen(
        _onDataReceived,
        onDone: _onConnectionLost,
        onError: (Object e) {
          _lastError = 'Connection error: $e';
          _onConnectionLost();
        },
        cancelOnError: true,
      );

      return true;
    } on TimeoutException {
      _lastError = 'Connection timed out. Is the HC-05 powered on?';
      _status = ConnectionStatus.disconnected;
      notifyListeners();
      _startAutoReconnect();
      return false;
    } catch (e) {
      _lastError = 'Failed to connect: $e';
      _status = ConnectionStatus.disconnected;
      notifyListeners();
      _startAutoReconnect();
      return false;
    }
  }

  void _onConnectionLost() {
    if (_status == ConnectionStatus.disconnected) return;
    _status = ConnectionStatus.disconnected;
    _lastError ??= 'Bluetooth connection was lost.';
    notifyListeners();
    _startAutoReconnect();
  }

  Future<void> disconnect({bool userInitiated = true}) async {
    _cancelReconnectTimer();
    try {
      await _connection?.finish();
    } catch (_) {
      // ignore, connection may already be gone
    }
    _connection = null;
    _status = ConnectionStatus.disconnected;
    if (userInitiated) _lastError = null;
    notifyListeners();
  }

  /// Manual "Reconnect" button handler.
  Future<void> manualReconnect() async {
    final device = _lastDevice;
    if (device == null) return;
    await connect(device);
  }

  void _startAutoReconnect() {
    _cancelReconnectTimer();
    _reconnectTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (_status == ConnectionStatus.connected) {
        _cancelReconnectTimer();
        return;
      }
      final device = _lastDevice;
      if (device != null) {
        await connect(device);
      }
    });
  }

  void _cancelReconnectTimer() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  void _onDataReceived(Uint8List data) {
    // Decode leniently: garbled/partial multi-byte sequences at chunk
    // boundaries should not crash the parser.
    final chunk = utf8.decode(data, allowMalformed: true);
    _lineBuffer.write(chunk);

    // Split on newline; keep any trailing partial line in the buffer.
    final combined = _lineBuffer.toString();
    if (!combined.contains('\n')) return;

    final lines = combined.split('\n');
    final trailing = lines.removeLast(); // may be partial or empty
    _lineBuffer
      ..clear()
      ..write(trailing);

    for (final rawLine in lines) {
      final parsed = TankData.tryParse(rawLine);
      if (parsed == null) continue; // malformed line: drop it, keep going
      _current = parsed;
      _history.add(parsed);
      if (_history.length > maxHistory) {
        _history.removeAt(0);
      }
      _checkThresholds(parsed);
    }
    notifyListeners();
  }

  void _checkThresholds(TankData data) {
    if (!settings.notificationsEnabled) return;

    final isLow = data.level <= settings.lowThreshold ||
        data.status.toLowerCase() == 'low';
    final isFull =
        data.level >= settings.highThreshold || data.status.toLowerCase() == 'full';

    if (isLow && !_lowAlertActive) {
      _lowAlertActive = true;
      NotificationService.instance.showLowLevelAlert(data.level);
    } else if (!isLow) {
      _lowAlertActive = false;
    }

    if (isFull && !_fullAlertActive) {
      _fullAlertActive = true;
      NotificationService.instance.showTankFullAlert();
    } else if (!isFull) {
      _fullAlertActive = false;
    }
  }

  @override
  void dispose() {
    _cancelReconnectTimer();
    _connection?.dispose();
    super.dispose();
  }
}
