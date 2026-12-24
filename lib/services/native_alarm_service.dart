import 'package:flutter/services.dart';

class NativeAlarmService {
  NativeAlarmService._();

  static const MethodChannel _channel = MethodChannel('com.chinmay.khataapp/alarms');

  static Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
  }) async {
    await _channel.invokeMethod<void>('scheduleAlarm', {
      'id': id,
      'title': title,
      'body': body,
      'triggerAt': scheduledAt.millisecondsSinceEpoch,
    });
  }

  static Future<void> cancel(int id) async {
    await _channel.invokeMethod<void>('cancelAlarm', {'id': id});
  }
}
