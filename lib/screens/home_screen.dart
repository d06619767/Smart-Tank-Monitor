import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/tank_data_model.dart';
import '../services/bluetooth_service.dart';
import '../theme/app_theme.dart';
import 'connect_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final service = context.watch<TankBluetoothService>();
    final data = service.current;
    final isConnected = service.status == ConnectionStatus.connected;
    final isConnecting = service.status == ConnectionStatus.connecting;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Tank Monitor'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                const SizedBox(height: 8),
                _ConnectionBadge(status: service.status),
                const SizedBox(height: 16),
                Center(child: _WaterGauge(level: data.level)),
                const SizedBox(height: 16),
                Center(child: _StatusChip(status: data.status)),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    data.timestamp.millisecondsSinceEpoch == 0
                        ? 'No data yet'
                        : 'Last updated: ${DateFormat('hh:mm:ss a').format(data.timestamp)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text('Recent Readings',
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                const SizedBox(height: 8),
                _HistoryChart(history: service.history),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: isConnecting
                              ? null
                              : () => service.manualReconnect(),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Reconnect'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            service.disconnect();
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                  builder: (_) => const ConnectScreen()),
                            );
                          },
                          icon: const Icon(Icons.bluetooth_disabled),
                          label: const Text('Change Device'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (!isConnected) _DisconnectedBanner(isConnecting: isConnecting),
        ],
      ),
    );
  }
}

class _ConnectionBadge extends StatelessWidget {
  final ConnectionStatus status;
  const _ConnectionBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    late final Color color;
    late final String label;
    late final IconData icon;

    switch (status) {
      case ConnectionStatus.connected:
        color = Colors.green;
        label = 'Connected';
        icon = Icons.bluetooth_connected;
        break;
      case ConnectionStatus.connecting:
        color = Colors.amber.shade800;
        label = 'Connecting...';
        icon = Icons.bluetooth_searching;
        break;
      case ConnectionStatus.disconnected:
        color = Colors.red;
        label = 'Disconnected';
        icon = Icons.bluetooth_disabled;
        break;
    }

    return Center(
      child: Chip(
        avatar: Icon(icon, color: color, size: 18),
        label: Text(label),
        labelStyle: TextStyle(color: color, fontWeight: FontWeight.w600),
        backgroundColor: color.withOpacity(0.12),
        side: BorderSide(color: color.withOpacity(0.4)),
      ),
    );
  }
}

/// Animated circular gauge showing the current water level percentage.
class _WaterGauge extends StatelessWidget {
  final int level;
  const _WaterGauge({required this.level});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: level.toDouble()),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, animatedLevel, _) {
        return SizedBox(
          width: 220,
          height: 220,
          child: CustomPaint(
            painter: _GaugePainter(
              percent: animatedLevel / 100,
              trackColor: scheme.surfaceContainerHighest,
              fillColor: scheme.primary,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${animatedLevel.round()}%',
                    style: Theme.of(context)
                        .textTheme
                        .displaySmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  Text('Water Level',
                      style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double percent; // 0..1
  final Color trackColor;
  final Color fillColor;

  _GaugePainter({
    required this.percent,
    required this.trackColor,
    required this.fillColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 12;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round;

    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round;

    const startAngle = -math.pi / 2;
    final sweepAngle = 2 * math.pi * percent.clamp(0.0, 1.0);

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      fillPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _GaugePainter oldDelegate) =>
      oldDelegate.percent != percent ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.trackColor != trackColor;
}

class _StatusChip extends StatefulWidget {
  final String status;
  const _StatusChip({required this.status});

  @override
  State<_StatusChip> createState() => _StatusChipState();
}

class _StatusChipState extends State<_StatusChip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.statusColor(widget.status);
    final isFilling = widget.status.toLowerCase() == 'filling';

    Widget icon = Icon(_iconFor(widget.status), color: color, size: 20);
    if (isFilling) {
      icon = FadeTransition(
        opacity: Tween(begin: 0.4, end: 1.0).animate(_pulseController),
        child: icon,
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const SizedBox(width: 8),
          Text(
            widget.status,
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  IconData _iconFor(String status) {
    switch (status.toLowerCase()) {
      case 'ok':
        return Icons.check_circle_outline;
      case 'filling':
        return Icons.water_drop_outlined;
      case 'full':
        return Icons.warning_amber_outlined;
      case 'low':
        return Icons.error_outline;
      default:
        return Icons.help_outline;
    }
  }
}

class _HistoryChart extends StatelessWidget {
  final List<TankData> history;
  const _HistoryChart({required this.history});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (history.isEmpty) {
      return const SizedBox(
        height: 180,
        child: Center(child: Text('Waiting for readings...')),
      );
    }

    final spots = <FlSpot>[
      for (var i = 0; i < history.length; i++)
        FlSpot(i.toDouble(), history[i].level.toDouble()),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        height: 200,
        child: LineChart(
          LineChartData(
            minY: 0,
            maxY: 100,
            gridData: const FlGridData(show: true, drawVerticalLine: false),
            titlesData: FlTitlesData(
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 25,
                  reservedSize: 32,
                  getTitlesWidget: (value, meta) =>
                      Text('${value.toInt()}%', style: const TextStyle(fontSize: 10)),
                ),
              ),
              bottomTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            ),
            borderData: FlBorderData(show: false),
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isCurved: true,
                color: scheme.primary,
                barWidth: 3,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(
                  show: true,
                  color: scheme.primary.withOpacity(0.15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DisconnectedBanner extends StatelessWidget {
  final bool isConnecting;
  const _DisconnectedBanner({required this.isConnecting});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Material(
        color: Colors.red.shade700,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(
                  isConnecting ? Icons.bluetooth_searching : Icons.wifi_off,
                  color: Colors.white,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isConnecting
                        ? 'Reconnecting to device...'
                        : 'Bluetooth disconnected. Retrying every 5 seconds.',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
