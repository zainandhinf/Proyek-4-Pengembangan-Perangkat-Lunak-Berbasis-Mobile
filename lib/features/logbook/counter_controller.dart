import 'package:shared_preferences/shared_preferences.dart';

class CounterController {
  int _counter = 0;
  int _step = 1;
  List<String> _log = [];

  int get counter => _counter;
  int get step => _step;
  List<String> get log => List.unmodifiable(_log);

  // void setStep(int step) {
  //   _step = step;
  // }

  void setStep(int step) {
    if (step > 0) {
      _step = step;
    }
  }

  void increment(String username) {
    _counter += _step;
    _addLog("Incremented by $_step", username);
    saveLastValue(_counter, username);
  }

  // void decrement(String username) {
  //   _counter -= _step;
  //   _addLog("Decremented by $_step", username);
  //   saveLastValue(_counter, username);
  // }

  void decrement(String username) {
    if (_counter - _step >= 0) {
      _counter -= _step;
      _addLog("Decremented by $_step", username);
      saveLastValue(_counter, username);
    } else {
      _counter = 0;
      _addLog("Attempted decrement below 0, set to 0", username);
      saveLastValue(_counter, username);
    }
  }

  void reset(String username) {
    _counter = 0;
    _addLog("Counter reset to 0", username);
    saveLastValue(_counter, username);
  }

  void _addLog(String message, String username) {
    final timestamp = DateTime.now().toString().split('.').first;
    _log.insert(0, "[$timestamp] $message");

    if (_log.length > 5) {
      _log.removeLast();
    }

    saveLogs(username);
  }

  Future<void> saveLogs(String username) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('logs_$username', _log);
  }

  Future<void> loadLogs(String username) async {
    final prefs = await SharedPreferences.getInstance();
    _log = prefs.getStringList('logs_$username') ?? [];
  }

  Future<void> saveLastValue(int value, String username) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('last_counter$username', value);
  }

  Future<void> loadLastValue(String username) async {
    final prefs = await SharedPreferences.getInstance();
    _counter = prefs.getInt('last_counter$username') ?? 0;
    await loadLogs(username);
  }
}
