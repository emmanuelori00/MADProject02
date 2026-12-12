import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

String utcDay([DateTime? time]) =>
    (time ?? DateTime.now()).toUtc().toIso8601String().substring(0, 10);

// A lower raw reading means the phone restarted. A new day starts a new baseline.
Map<String, dynamic> applyReading(
  Map<String, dynamic>? saved,
  int raw,
  String day,
) {
  if (raw < 0) throw ArgumentError('Negative sensor reading.');
  if (saved == null || saved['day'] != day) {
    return {'day': day, 'raw': raw, 'total': 0};
  }
  final previous = saved['raw'] as int;
  final delta = raw >= previous ? raw - previous : 0;
  return {'day': day, 'raw': raw, 'total': (saved['total'] as int) + delta};
}

class StepTracker extends ChangeNotifier {
  StreamSubscription<StepCount>? subscription;
  String message =
      'Allow activity access to count steps while StepQuest is open.';
  int total = 0;
  String day = utcDay();
  DateTime? lastReading;
  Future<void> queue = Future.value();
  bool closed = false;

  Future<void> start() async {
    final permission = await Permission.activityRecognition.request();
    if (!permission.isGranted) {
      message = 'Activity access was denied. You can allow it in phone settings. No steps were added.';
      notifyListeners();
      return;
    }
    await subscription?.cancel();
    message = 'Waiting for a step reading. Some emulators have no step sensor.';
    notifyListeners();
    subscription = Pedometer.stepCountStream.listen(
      (reading) {
        queue = queue
            .then((_) async {
              final prefs = await SharedPreferences.getInstance();
              final text = prefs.getString('stepquest_sensor');
              final saved = text == null
                  ? null
                  : Map<String, dynamic>.from(jsonDecode(text));
              final next = applyReading(saved, reading.steps, utcDay());
              await prefs.setString('stepquest_sensor', jsonEncode(next));
              if (closed) return;
              total = next['total'] as int;
              day = next['day'] as String;
              lastReading = DateTime.now();
              message = 'Counting from the first reading of this UTC day.';
              notifyListeners();
            })
            .catchError((Object error) {
              if (!closed) {
                message = 'Could not save the reading. Try again.';
                notifyListeners();
              }
            });
      },
      onError: (Object error) {
        message = 'Step sensor unavailable. No steps were added.';
        notifyListeners();
      },
    );
  }

  @override
  void dispose() {
    closed = true;
    subscription?.cancel();
    super.dispose();
  }
}
