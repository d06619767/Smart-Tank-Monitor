import 'package:shared_preferences/shared_preferences.dart';

/// Holds user-configurable alert thresholds and notification preference.
/// Persisted to SharedPreferences so they survive app restarts.
class SettingsModel {
  int lowThreshold;
  int highThreshold; // "Full" threshold
  bool notificationsEnabled;

  SettingsModel({
    this.lowThreshold = 20,
    this.highThreshold = 90,
    this.notificationsEnabled = true,
  });

  static const _kLow = 'low_threshold';
  static const _kHigh = 'high_threshold';
  static const _kNotif = 'notifications_enabled';

  static Future<SettingsModel> load() async {
    final prefs = await SharedPreferences.getInstance();
    return SettingsModel(
      lowThreshold: prefs.getInt(_kLow) ?? 20,
      highThreshold: prefs.getInt(_kHigh) ?? 90,
      notificationsEnabled: prefs.getBool(_kNotif) ?? true,
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kLow, lowThreshold);
    await prefs.setInt(_kHigh, highThreshold);
    await prefs.setBool(_kNotif, notificationsEnabled);
  }
}
