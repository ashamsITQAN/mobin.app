// The plans' reminders on this device (the web app's pushRems and pushSync). On the web a worker sends them as Web Push
// at the reader's time each day; on the phone they are the phone's own notifications, set again whenever the plans
// change and when the app opens, so the place told is the wird the reader is on. They come with the app closed.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../ui/colors.dart' show ar;
import 'plans.dart';

/// One plan's reminder: at [hour]:[minute] every [every] days from the plan's [start], not before the day [from]
/// (a wird done ahead of time is not asked for again that day); [page] is where the wird begins.
@immutable
class Reminder {
  const Reminder({
    required this.id,
    required this.hour,
    required this.minute,
    required this.every,
    required this.start,
    required this.from,
    required this.title,
    required this.body,
    required this.page,
  });
  final String id;
  final int hour, minute, every;

  /// Midnights, in milliseconds.
  final int start, from;
  final String title, body;
  final int page;

  /// The first day it is due: [from], or the next day of the plan's rhythm after it.
  DateTime firstDay() {
    var d = DateTime.fromMillisecondsSinceEpoch(from);
    final s = DateTime.fromMillisecondsSinceEpoch(start);
    if (every > 1) {
      final gone = DateTime(d.year, d.month, d.day).difference(DateTime(s.year, s.month, s.day)).inDays;
      final r = gone % every;
      if (r != 0) d = DateTime(d.year, d.month, d.day + every - r);
    }
    return DateTime(d.year, d.month, d.day);
  }

  @override
  bool operator ==(Object other) =>
      other is Reminder &&
      other.id == id &&
      other.hour == hour &&
      other.minute == minute &&
      other.every == every &&
      other.start == start &&
      other.from == from &&
      other.title == title &&
      other.body == body &&
      other.page == page;

  @override
  int get hashCode => Object.hash(id, hour, minute, every, start, from, title, body, page);
}

/// The reminders the plans ask for now (pushRems).
List<Reminder> remindersOf(Mushaf m, List<Map<String, dynamic>> plans, int now) => [
  for (final pl in plans)
    if (pl['rem'] case {'on': true} && final rem)
      () {
        final segs = planSegsOf(pl), i = planCur(pl) < 0 ? 0 : planCur(pl), ev = planEvery(pl), start = (pl['start'] as num).toInt();
        final at = '${rem['at'] ?? '06:00'}'.split(':');
        return Reminder(
          id: '${pl['id']}',
          hour: int.tryParse(at[0]) ?? 6,
          minute: int.tryParse(at.length > 1 ? at[1] : '0') ?? 0,
          every: ev,
          start: start,
          from: dayOf(now) > start + i * ev * day ? dayOf(now) : dayOf(start + i * ev * day),
          title: 'وردك من ${planKindName('${pl['kind']}')}',
          body: 'الورد ${ar(i + 1)} من ${ar(segs.length)}: ${m.segText(segs[i])}',
          page: m.gPage(segs[i][0]),
        );
      }(),
];

/// Where the reminders go.
abstract class Reminders {
  /// Asks to send them: true when the phone lets the app.
  Future<bool> ask();

  /// Whether the phone lets the app already, without asking the reader.
  Future<bool> allowed();

  /// Sets these and only these.
  Future<void> set(List<Reminder> all);

  /// The page of the wird of a reminder the reader opened (once each).
  ValueListenable<int?> get opened;
}

/// None (tests, and a device that has no notifications): asking is said yes to, and nothing is sent.
class NoReminders implements Reminders {
  NoReminders();
  final List<Reminder> set_ = [];
  final _opened = ValueNotifier<int?>(null);

  @override
  Future<bool> ask() async => true;

  @override
  Future<bool> allowed() async => false;

  @override
  Future<void> set(List<Reminder> all) async => set_
    ..clear()
    ..addAll(all);

  @override
  ValueListenable<int?> get opened => _opened;
}

/// The phone's own notifications.
class PhoneReminders implements Reminders {
  final _plugin = FlutterLocalNotificationsPlugin();
  final _opened = ValueNotifier<int?>(null);
  Future<void>? _ready;
  List<Reminder>? _last;

  /// How far ahead the reminders of a plan whose wirds are days apart are set one by one (they are set again each time
  /// the app opens).
  static const _ahead = 40;

  @override
  ValueListenable<int?> get opened {
    unawaited(_start());
    return _opened;
  }

  Future<void> _start() => _ready ??= () async {
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier));
    } catch (_) {
      // (a zone the table does not know: the phone's offset now)
      tz.setLocalLocation(tz.UTC);
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestSoundPermission: false, requestBadgePermission: false),
      ),
      onDidReceiveNotificationResponse: (r) => _open(r.payload),
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) _open(launch!.notificationResponse?.payload);
  }();

  void _open(String? payload) {
    final page = int.tryParse(payload ?? '');
    if (page != null) {
      _opened.value = null;
      _opened.value = page;
    }
  }

  @override
  Future<bool> ask() async {
    try {
      await _start();
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) return await android.requestNotificationsPermission() ?? false;
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) return await ios.requestPermissions(alert: true, sound: true) ?? false;
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> allowed() async {
    try {
      await _start();
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) return await android.areNotificationsEnabled() ?? false;
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      return (await ios?.checkPermissions())?.isEnabled ?? false;
    } catch (_) {
      return false;
    }
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails('wird', 'تذكير الورد', channelDescription: 'تذكير بورد الخطة في الوقت الذي تختاره', importance: Importance.high, priority: Priority.high),
    iOS: DarwinNotificationDetails(),
  );

  @override
  Future<void> set(List<Reminder> all) async {
    if (listEquals(all, _last)) return;
    _last = all;
    try {
      await _start();
      await _plugin.cancelAllPendingNotifications();
      var id = 0;
      final now = tz.TZDateTime.now(tz.local);
      for (final r in all) {
        final first = r.firstDay();
        var at = tz.TZDateTime(tz.local, first.year, first.month, first.day, r.hour, r.minute);
        if (r.every == 1) {
          // each day at its time: the first one that has not passed
          while (at.isBefore(now)) {
            at = tz.TZDateTime(tz.local, at.year, at.month, at.day + 1, r.hour, r.minute);
          }
          await _plugin.zonedSchedule(
            id: id++,
            scheduledDate: at,
            notificationDetails: _details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            title: r.title,
            body: r.body,
            payload: '${r.page}',
            matchDateTimeComponents: DateTimeComponents.time,
          );
          continue;
        }
        for (var k = 0, n = 0; n < _ahead && k < _ahead * r.every; k += r.every) {
          final d = tz.TZDateTime(tz.local, at.year, at.month, at.day + k, r.hour, r.minute);
          if (d.isBefore(now)) continue;
          n++;
          await _plugin.zonedSchedule(
            id: id++,
            scheduledDate: d,
            notificationDetails: _details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            title: r.title,
            body: r.body,
            payload: '${r.page}',
          );
        }
      }
    } catch (_) {
      _last = null; // (tried again at the next change)
    }
  }
}
