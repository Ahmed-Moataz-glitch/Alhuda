import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:alhuda/core/services/adhan_audio_service.dart';
import 'package:alhuda/core/services/notification_services.dart';
import 'package:alhuda/core/utils/egypt_dst_helper.dart';
import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hijri_date/hijri_date.dart';
import 'package:muslim_data_flutter/muslim_data_flutter.dart';
import 'package:path_provider/path_provider.dart';

@pragma('vm:entry-point')
void prayerAlarmCallback(int id) async {
  // Native AdhanForegroundService already handles exact Adhan playback, WakeLock,
  // full-screen activity, and notification natively.
  // Returning immediately prevents duplicate notifications and restarting/duplicate audio.
  return;
}

@pragma('vm:entry-point')
void prePrayerAlarmCallback(int id) async {
  // Native AdhanAlarmReceiver already handles pre-prayer voice alert natively.
  // Returning immediately prevents duplicate / echoing voice playback.
  return;
}

@pragma('vm:entry-point')
void persistentNotificationAlarmCallback(int id) async {
  // Native AdhanAlarmReceiver (ACTION_UPDATE_NOTIFICATION) handles persistent
  // notification transitions natively without overwriting active Adhan playback.
  return;
}

class PrayerSchedulerService {
  static final PrayerSchedulerService _instance =
      PrayerSchedulerService._internal();

  factory PrayerSchedulerService() => _instance;

  PrayerSchedulerService._internal();

  Future<void> _syncQueue = Future.value();
  String? _lastScheduledDateKey;

  static String _formatDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  bool get needsDailyReschedule =>
      _lastScheduledDateKey != _formatDateKey(DateTime.now());

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _syncQueue = _syncQueue.catchError((_) {}).then((_) async {
      try {
        final res = await action();
        if (!completer.isCompleted) completer.complete(res);
      } catch (e, st) {
        if (!completer.isCompleted) completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  static const int idFajr = 1001;
  static const int idDhuhr = 1002;
  static const int idAsr = 1003;
  static const int idMaghrib = 1004;
  static const int idIsha = 1005;

  static const int idPreFajr = 2001;
  static const int idPreDhuhr = 2002;
  static const int idPreAsr = 2003;
  static const int idPreMaghrib = 2004;
  static const int idPreIsha = 2005;

  static const Map<String, int> prayerNameToId = {
    'الفجر': idFajr,
    'الظهر': idDhuhr,
    'العصر': idAsr,
    'المغرب': idMaghrib,
    'العشاء': idIsha,
  };

  static const Map<String, int> prePrayerNameToId = {
    'الفجر': idPreFajr,
    'الظهر': idPreDhuhr,
    'العصر': idPreAsr,
    'المغرب': idPreMaghrib,
    'العشاء': idPreIsha,
  };

  /// Normalizes any day-offset prayer alarm id (e.g. 1001, 1101, 1201) to the base id (1001).
  static int basePrayerId(int id) {
    if (id >= 1000 && id < 2000) {
      return 1000 + (id % 100);
    }
    return id;
  }

  static int basePrePrayerId(int id) {
    if (id >= 2000 && id < 3000) {
      return 2000 + (id % 100);
    }
    return id;
  }

  static String prayerNameFromId(int id) {
    final base = basePrayerId(id);
    switch (base) {
      case idFajr:
        return 'الفجر';
      case idDhuhr:
        return 'الظهر';
      case idAsr:
        return 'العصر';
      case idMaghrib:
        return 'المغرب';
      case idIsha:
        return 'العشاء';
      default:
        return 'الصلاة';
    }
  }

  static String prayerNameFromPreId(int id) {
    final base = basePrePrayerId(id);
    switch (base) {
      case idPreFajr:
        return 'الفجر';
      case idPreDhuhr:
        return 'الظهر';
      case idPreAsr:
        return 'العصر';
      case idPreMaghrib:
        return 'المغرب';
      case idPreIsha:
        return 'العشاء';
      default:
        return 'الصلاة';
    }
  }

  Future<void> saveScheduleConfig({
    required Location location,
    CalculationMethod method = CalculationMethod.egypt,
    EgyptDstMode dstMode = EgyptDstMode.auto,
    int manualMinutesOffset = 0,
  }) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/alhuda_prayer_schedule_config.json');
      final data = {
        'location': {
          'id': location.id,
          'name': location.name,
          'countryName': location.countryName,
          'countryCode': location.countryCode,
          'latitude': location.latitude,
          'longitude': location.longitude,
          'hasFixedPrayerTime': location.hasFixedPrayerTime,
        },
        'method': method.name,
        'dstMode': dstMode.name,
        'manualMinutesOffset': manualMinutesOffset,
      };
      await file.writeAsString(jsonEncode(data), flush: true);
    } catch (e) {
      debugPrint('Error saving schedule config: $e');
    }
  }

  Future<Map<String, dynamic>?> loadScheduleConfig() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/alhuda_prayer_schedule_config.json');
      if (await file.exists()) {
        final content = await file.readAsString();
        return jsonDecode(content) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('Error loading schedule config: $e');
    }
    return null;
  }

  /// Schedules upcoming prayers for the next 7 days in a rolling window.
  /// Sunrise is explicitly excluded from scheduling.
  Future<void> scheduleUpcomingPrayers(
    PrayerTime? prayerTime, {
    Location? location,
    CalculationMethod? method,
    EgyptDstMode? dstMode,
    int? manualMinutesOffset,
  }) {
    return _enqueue(
      () => _scheduleUpcomingPrayersInternal(
        prayerTime,
        location: location,
        method: method,
        dstMode: dstMode,
        manualMinutesOffset: manualMinutesOffset,
      ),
    );
  }

  Future<void> _scheduleUpcomingPrayersInternal(
    PrayerTime? prayerTime, {
    Location? location,
    CalculationMethod? method,
    EgyptDstMode? dstMode,
    int? manualMinutesOffset,
  }) async {
    if (!Platform.isAndroid) return;

    final muslimRepo = MuslimRepository();
    final now = DateTime.now();

    Location activeLocation;
    CalculationMethod activeMethod = method ?? CalculationMethod.egypt;
    EgyptDstMode activeDstMode = dstMode ?? EgyptDstMode.auto;
    int activeOffset = manualMinutesOffset ?? 0;

    if (location != null) {
      activeLocation = location;
      await saveScheduleConfig(
        location: location,
        method: activeMethod,
        dstMode: activeDstMode,
        manualMinutesOffset: activeOffset,
      );
    } else {
      final saved = await loadScheduleConfig();
      if (saved != null && saved['location'] != null) {
        final locMap = saved['location'] as Map<String, dynamic>;
        activeLocation = Location(
          id: locMap['id'] ?? 1,
          name: locMap['name'] ?? 'القاهرة',
          countryName: locMap['countryName'] ?? 'مصر',
          countryCode: locMap['countryCode'] ?? 'EG',
          latitude: (locMap['latitude'] as num?)?.toDouble() ?? 30.0444,
          longitude: (locMap['longitude'] as num?)?.toDouble() ?? 31.2357,
          hasFixedPrayerTime: locMap['hasFixedPrayerTime'] ?? false,
        );
        if (saved['method'] != null) {
          activeMethod = CalculationMethod.values.firstWhere(
            (m) => m.name == saved['method'],
            orElse: () => CalculationMethod.egypt,
          );
        }
        if (saved['dstMode'] != null) {
          activeDstMode = EgyptDstMode.values.firstWhere(
            (d) => d.name == saved['dstMode'],
            orElse: () => EgyptDstMode.auto,
          );
        }
        activeOffset = (saved['manualMinutesOffset'] as num?)?.toInt() ?? 0;
      } else {
        activeLocation = const Location(
          id: 1,
          name: 'القاهرة',
          countryName: 'مصر',
          countryCode: 'EG',
          latitude: 30.0444,
          longitude: 31.2357,
          hasFixedPrayerTime: false,
        );
      }
    }

    const int daysToSchedule = 7;
    final nativeAlarmsList = <Map<String, dynamic>>[];
    final dailySchedulesList = <Map<String, dynamic>>[];
    final selectedSound = AdhanAudioService().selectedSound;
    final adhanVolume = AdhanAudioService().adhanVolume;
    final isAlarmMode = AdhanAudioService().isAlarmMode;
    final preVolume = AdhanAudioService().prePrayerVolume;
    final preMinutes = AdhanAudioService().prePrayerMinutes;
    final rawRes = selectedSound.source.split('/').last.replaceAll('.mp3', '');
    final isPersistentEnabled =
        AdhanAudioService().isPersistentNotificationEnabled;

    PrayerTime? todayPrayersForTable;
    for (int dayOffset = 0; dayOffset < daysToSchedule; dayOffset++) {
      final targetDate = now.add(Duration(days: dayOffset));
      PrayerTime? dayPrayers;

      if (dayOffset == 0 && prayerTime != null) {
        dayPrayers = prayerTime;
      } else {
        try {
          final raw = await muslimRepo.getPrayerTimes(
            location: activeLocation,
            date: targetDate,
            attribute: PrayerAttribute(
              calculationMethod: activeMethod,
              asrMethod: AsrMethod.shafii,
              higherLatitudeMethod: HigherLatitudeMethod.angleBased,
            ),
          );
          if (raw != null) {
            dayPrayers = EgyptDstHelper.adjustPrayerTimesForEgypt(
              prayer: raw,
              location: activeLocation,
              date: targetDate,
              mode: activeDstMode,
              additionalMinutesOffset: activeOffset,
            );
          }
        } catch (e) {
          debugPrint('Error calculating prayer times for day $dayOffset: $e');
        }
      }

      if (dayPrayers == null) {
        if (prayerTime != null) {
          dayPrayers = PrayerTime(
            fajr: prayerTime.fajr.add(Duration(days: dayOffset)),
            sunrise: prayerTime.sunrise.add(Duration(days: dayOffset)),
            dhuhr: prayerTime.dhuhr.add(Duration(days: dayOffset)),
            asr: prayerTime.asr.add(Duration(days: dayOffset)),
            maghrib: prayerTime.maghrib.add(Duration(days: dayOffset)),
            isha: prayerTime.isha.add(Duration(days: dayOffset)),
          );
        } else {
          continue;
        }
      }

      if (dayOffset == 0) {
        todayPrayersForTable = dayPrayers;
      }

      try {
        final hDay = HijriDate.fromDate(targetDate);
        final dName = NotificationServices.getArabicDayName(targetDate.weekday);
        final mName = NotificationServices.getArabicHijriMonthName(hDay.hMonth);
        dailySchedulesList.add({
          'dateKey': _formatDateKey(targetDate),
          'hijriDate': '$dName، ${hDay.hDay} $mName ${hDay.hYear} هـ',
          'fajr': NotificationServices.formatPrayerTime(dayPrayers.fajr),
          'sunrise': NotificationServices.formatPrayerTime(dayPrayers.sunrise),
          'dhuhr': NotificationServices.formatPrayerTime(dayPrayers.dhuhr),
          'asr': NotificationServices.formatPrayerTime(dayPrayers.asr),
          'maghrib': NotificationServices.formatPrayerTime(dayPrayers.maghrib),
          'isha': NotificationServices.formatPrayerTime(dayPrayers.isha),
        });
      } catch (_) {}

      // Schedule only the 5 prescribed prayers. Sunrise is excluded!
      final dayPrayerList = [
        MapEntry(idFajr, dayPrayers.fajr),
        MapEntry(idDhuhr, dayPrayers.dhuhr),
        MapEntry(idAsr, dayPrayers.asr),
        MapEntry(idMaghrib, dayPrayers.maghrib),
        MapEntry(idIsha, dayPrayers.isha),
      ];

      for (final entry in dayPrayerList) {
        final baseId = entry.key;
        final alarmId = (dayOffset * 100) + baseId;
        final prayerName = prayerNameFromId(baseId);
        final scheduledTime = entry.value;

        // 1. Adhan Alarm (At Prayer Time)
        final isAdhanEnabled = AdhanAudioService().isPrayerAlertEnabled(prayerName);
        if (scheduledTime.isAfter(now) && isAdhanEnabled) {
          nativeAlarmsList.add({
            'id': alarmId,
            'type': 'ADHAN',
            'triggerAtMillis': scheduledTime.millisecondsSinceEpoch,
            'prayerName': prayerName,
            'soundId': selectedSound.id,
            'rawRes': rawRes,
            'title': selectedSound.title,
            'muadhin': selectedSound.muadhin,
            'volume': adhanVolume,
            'isAlarmMode': isAlarmMode,
          });
        }
        // Always cancel AndroidAlarmManager alarm so only native AdhanForegroundService triggers
        try {
          await AndroidAlarmManager.cancel(alarmId);
        } catch (_) {}

        // 2. Pre-Prayer Alarm (e.g. 15 minutes before prayer)
        final preTime = scheduledTime.subtract(Duration(minutes: preMinutes));
        final preAlarmId = (dayOffset * 100) + (baseId + 1000);
        final isPreEnabled = AdhanAudioService().isPrePrayerAlertEnabledFor(prayerName);

        if (preTime.isAfter(now) && isPreEnabled) {
          final preKey = NotificationServices.prayerNameToKey(prayerName);
          nativeAlarmsList.add({
            'id': preAlarmId,
            'type': 'PRE_PRAYER',
            'triggerAtMillis': preTime.millisecondsSinceEpoch,
            'prayerName': prayerName,
            'rawRes': 'pre_prayer_$preKey',
            'volume': preVolume,
            'prePrayerMinutes': preMinutes,
          });
        }
        // Always cancel AndroidAlarmManager alarm so only native AdhanAlarmReceiver triggers
        try {
          await AndroidAlarmManager.cancel(preAlarmId);
        } catch (_) {}

        // 3. Persistent Notification Refresh Alarms (native-only so background Dart never overwrites active Adhan)
        if (isPersistentEnabled) {
          final notifAlarmId = (dayOffset * 100) + (baseId + 2000);
          // Only schedule NOTIFICATION_UPDATE at exact prayer time when Adhan is disabled for this prayer;
          // otherwise AdhanForegroundService owns the notification at prayer time and refreshes on stop.
          if (scheduledTime.isAfter(now) && !isAdhanEnabled) {
            nativeAlarmsList.add({
              'id': notifAlarmId,
              'type': 'NOTIFICATION_UPDATE',
              'triggerAtMillis': scheduledTime.millisecondsSinceEpoch,
              'prayerName': prayerName,
            });
          }

          final switchAlarmId = (dayOffset * 100) + (baseId + 2100);
          final switchTime = scheduledTime.add(const Duration(minutes: 4));
          if (switchTime.isAfter(now)) {
            nativeAlarmsList.add({
              'id': switchAlarmId,
              'type': 'NOTIFICATION_SWITCH',
              'triggerAtMillis': switchTime.millisecondsSinceEpoch,
              'prayerName': prayerName,
            });
          }
          try {
            await AndroidAlarmManager.cancel(notifAlarmId);
            await AndroidAlarmManager.cancel(switchAlarmId);
          } catch (_) {}
        }
      }

      // 4. Sunrise persistent notification alarm (Sunrise has no Adhan, but triggers transition to Dhuhr countdown)
      if (isPersistentEnabled) {
        final sunriseAlarmId = (dayOffset * 100) + 2006;
        if (dayPrayers.sunrise.isAfter(now)) {
          nativeAlarmsList.add({
            'id': sunriseAlarmId,
            'type': 'NOTIFICATION_UPDATE',
            'triggerAtMillis': dayPrayers.sunrise.millisecondsSinceEpoch,
            'prayerName': 'الشروق',
          });
        }
        try {
          await AndroidAlarmManager.cancel(sunriseAlarmId);
        } catch (_) {}

        // 5. Midnight sync alarm to refresh Hijri date and daily schedule table at 00:00:05
        if (dayOffset > 0) {
          final midnightAlarmId = (dayOffset * 100) + 2099;
          final midnightSyncTime = DateTime(
            targetDate.year,
            targetDate.month,
            targetDate.day,
            0,
            0,
            5,
          );
          if (midnightSyncTime.isAfter(now)) {
            nativeAlarmsList.add({
              'id': midnightAlarmId,
              'type': 'MIDNIGHT_SYNC',
              'triggerAtMillis': midnightSyncTime.millisecondsSinceEpoch,
              'prayerName': '',
            });
          }
        }
      }
    }

    // Build timetable and hijri string to cache in native SharedPreferences
    String nativeScheduleTable = '';
    String nativeHijriDate = '';
    try {
      final h = HijriDate.now();
      final dayName = NotificationServices.getArabicDayName(now.weekday);
      final monthName = NotificationServices.getArabicHijriMonthName(h.hMonth);
      nativeHijriDate = '$dayName، ${h.hDay} $monthName ${h.hYear} هـ';
    } catch (_) {}

    try {
      final todayPrayers = prayerTime ?? todayPrayersForTable;
      if (todayPrayers != null) {
        final fTime = NotificationServices.formatPrayerTime(todayPrayers.fajr);
        final sTime = NotificationServices.formatPrayerTime(todayPrayers.sunrise);
        final dTime = NotificationServices.formatPrayerTime(todayPrayers.dhuhr);
        final aTime = NotificationServices.formatPrayerTime(todayPrayers.asr);
        final mTime = NotificationServices.formatPrayerTime(todayPrayers.maghrib);
        final iTime = NotificationServices.formatPrayerTime(todayPrayers.isha);
        nativeScheduleTable = [
          'الفجر: $fTime  •  الشروق: $sTime',
          'الظهر: $dTime  •  العصر: $aTime',
          'المغرب: $mTime  •  العشاء: $iTime',
        ].join('\n');
      }
    } catch (_) {}

    // Schedule exact native alarms for 100% reliability in Doze/Lock screen
    try {
      const channel = MethodChannel('com.example.alhuda/adhan');
      await channel.invokeMethod('scheduleNativeAlarms', {
        'alarms': nativeAlarmsList,
        'scheduleTable': nativeScheduleTable,
        'hijriDate': nativeHijriDate,
        'dailySchedules': dailySchedulesList,
      });
      _lastScheduledDateKey = _formatDateKey(now);
    } catch (e) {
      debugPrint('Error invoking scheduleNativeAlarms: $e');
    }

    // Immediately refresh persistent notification if enabled
    if (isPersistentEnabled) {
      await _updatePersistentPrayerNotificationInternal(prayerTime: prayerTime);
    }
  }

  Future<void> updatePersistentPrayerNotification({
    PrayerTime? prayerTime,
    String? activePrayerName,
    DateTime? minAfterTime,
  }) {
    return _enqueue(
      () => _updatePersistentPrayerNotificationInternal(
        prayerTime: prayerTime,
        activePrayerName: activePrayerName,
        minAfterTime: minAfterTime,
      ),
    );
  }

  Future<void> _updatePersistentPrayerNotificationInternal({
    PrayerTime? prayerTime,
    String? activePrayerName,
    DateTime? minAfterTime,
  }) async {
    if (!Platform.isAndroid) return;
    if (!AdhanAudioService().isPersistentNotificationEnabled) {
      await NotificationServices.cancelPersistentPrayerNotification();
      return;
    }

    // Never overwrite the high-priority active Adhan foreground service notification
    if (activePrayerName == null || activePrayerName.isEmpty) {
      try {
        const ch = MethodChannel('com.example.alhuda/adhan');
        final isNativePlaying =
            await ch.invokeMethod<bool>('isNativeForegroundPlaying') ?? false;
        if (isNativePlaying) {
          return;
        }
      } catch (_) {}
    }

    String? currentActivePrayer = activePrayerName;
    if (currentActivePrayer == null || currentActivePrayer.isEmpty) {
      final isPlayingAdhan = await AdhanAudioService.instance.isAdhanActive();
      if (isPlayingAdhan) {
        try {
          const ch = MethodChannel('com.example.alhuda/adhan');
          final nativePrayer =
              await ch.invokeMethod<String>('getCurrentAdhanPrayerName');
          if (nativePrayer != null && nativePrayer.isNotEmpty) {
            currentActivePrayer = nativePrayer;
          }
        } catch (_) {}
      }
    }

    final rawNow = DateTime.now();
    final now = (minAfterTime != null && minAfterTime.isAfter(rawNow))
        ? minAfterTime
        : rawNow;
    PrayerTime? prayers = prayerTime;

    final saved = await loadScheduleConfig();
    Location activeLocation;
    CalculationMethod activeMethod = CalculationMethod.egypt;
    EgyptDstMode activeDstMode = EgyptDstMode.auto;
    int activeOffset = 0;

    if (saved != null && saved['location'] != null) {
      final locMap = saved['location'] as Map<String, dynamic>;
      activeLocation = Location(
        id: locMap['id'] ?? 1,
        name: locMap['name'] ?? 'القاهرة',
        countryName: locMap['countryName'] ?? 'مصر',
        countryCode: locMap['countryCode'] ?? 'EG',
        latitude: (locMap['latitude'] as num?)?.toDouble() ?? 30.0444,
        longitude: (locMap['longitude'] as num?)?.toDouble() ?? 31.2357,
        hasFixedPrayerTime: locMap['hasFixedPrayerTime'] ?? false,
      );
      if (saved['method'] != null) {
        activeMethod = CalculationMethod.values.firstWhere(
          (m) => m.name == saved['method'],
          orElse: () => CalculationMethod.egypt,
        );
      }
      if (saved['dstMode'] != null) {
        activeDstMode = EgyptDstMode.values.firstWhere(
          (d) => d.name == saved['dstMode'],
          orElse: () => EgyptDstMode.auto,
        );
      }
      activeOffset = (saved['manualMinutesOffset'] as num?)?.toInt() ?? 0;
    } else {
      activeLocation = const Location(
        id: 1,
        name: 'القاهرة',
        countryName: 'مصر',
        countryCode: 'EG',
        latitude: 30.0444,
        longitude: 31.2357,
        hasFixedPrayerTime: false,
      );
    }

    final muslimRepo = MuslimRepository();
    if (prayers == null) {
      try {
        final raw = await muslimRepo.getPrayerTimes(
          location: activeLocation,
          date: now,
          attribute: PrayerAttribute(
            calculationMethod: activeMethod,
            asrMethod: AsrMethod.shafii,
            higherLatitudeMethod: HigherLatitudeMethod.angleBased,
          ),
        );
        if (raw != null) {
          prayers = EgyptDstHelper.adjustPrayerTimesForEgypt(
            prayer: raw,
            location: activeLocation,
            date: now,
            mode: activeDstMode,
            additionalMinutesOffset: activeOffset,
          );
        }
      } catch (e) {
        debugPrint('Error getting prayer times for persistent notification: $e');
      }
    }

    if (prayers == null) return;

    final prescribedPrayers = [
      MapEntry('الفجر', prayers.fajr),
      MapEntry('الظهر', prayers.dhuhr),
      MapEntry('العصر', prayers.asr),
      MapEntry('المغرب', prayers.maghrib),
      MapEntry('العشاء', prayers.isha),
    ];

    // 1. If an Adhan is actively playing right now, show current prayer
    String displayPrayerName = '';
    DateTime displayPrayerTime = prayers.fajr;
    bool isNegativeCounter = false;
    int progressPercent = 0;
    DateTime scheduleDate = now;
    PrayerTime schedulePrayers = prayers;

    final activeName = currentActivePrayer;
    if (activeName != null && activeName.isNotEmpty) {
      final matched = prescribedPrayers.firstWhere(
        (e) => e.key == activeName,
        orElse: () => MapEntry(activeName, now),
      );
      displayPrayerName = matched.key;
      displayPrayerTime = matched.value;
      isNegativeCounter = true;
      progressPercent = 100;
    }

    // 2. Adhan is finished (or not playing): IMMEDIATELY show the upcoming next prayer!
    if (displayPrayerName.isEmpty) {
      final allPrayersWithSunrise = [
        MapEntry('الفجر', prayers.fajr),
        MapEntry('الشروق', prayers.sunrise),
        MapEntry('الظهر', prayers.dhuhr),
        MapEntry('العصر', prayers.asr),
        MapEntry('المغرب', prayers.maghrib),
        MapEntry('العشاء', prayers.isha),
      ];

      DateTime? prevTime;
      for (int i = 0; i < allPrayersWithSunrise.length; i++) {
        final current = allPrayersWithSunrise[i];
        if (now.isBefore(current.value)) {
          displayPrayerName = current.key;
          displayPrayerTime = current.value;
          isNegativeCounter = false;

          prevTime = (i > 0)
              ? allPrayersWithSunrise[i - 1].value
              : prayers.isha.subtract(const Duration(days: 1));
          break;
        }
      }

      // If after Isha window, next prayer is tomorrow's actual Fajr and schedule is tomorrow's
      if (displayPrayerName.isEmpty) {
        displayPrayerName = 'الفجر';
        final tomorrowDate = DateTime(now.year, now.month, now.day + 1, 12, 0);
        PrayerTime tomorrowPrayers = PrayerTime(
          fajr: prayers.fajr.add(const Duration(days: 1)),
          sunrise: prayers.sunrise.add(const Duration(days: 1)),
          dhuhr: prayers.dhuhr.add(const Duration(days: 1)),
          asr: prayers.asr.add(const Duration(days: 1)),
          maghrib: prayers.maghrib.add(const Duration(days: 1)),
          isha: prayers.isha.add(const Duration(days: 1)),
        );
        try {
          final rawTomorrow = await muslimRepo.getPrayerTimes(
            location: activeLocation,
            date: tomorrowDate,
            attribute: PrayerAttribute(
              calculationMethod: activeMethod,
              asrMethod: AsrMethod.shafii,
              higherLatitudeMethod: HigherLatitudeMethod.angleBased,
            ),
          );
          if (rawTomorrow != null) {
            tomorrowPrayers = EgyptDstHelper.adjustPrayerTimesForEgypt(
              prayer: rawTomorrow,
              location: activeLocation,
              date: tomorrowDate,
              mode: activeDstMode,
              additionalMinutesOffset: activeOffset,
            );
          }
        } catch (_) {}
        displayPrayerTime = tomorrowPrayers.fajr;
        scheduleDate = tomorrowDate;
        schedulePrayers = tomorrowPrayers;
        isNegativeCounter = false;
        prevTime = prayers.isha;
      }

      if (prevTime != null) {
        final totalSecs = displayPrayerTime.difference(prevTime).inSeconds;
        final elapsedSecs = now.difference(prevTime).inSeconds;
        if (totalSecs > 0) {
          progressPercent =
              ((elapsedSecs / totalSecs) * 100).round().clamp(0, 100);
        }
      }
    }

    // Hijri date string in authentic Arabic with day name for the target schedule day
    String hijriString = '';
    try {
      final h = HijriDate.fromDate(scheduleDate);
      final dayName = NotificationServices.getArabicDayName(scheduleDate.weekday);
      final monthName = NotificationServices.getArabicHijriMonthName(h.hMonth);
      hijriString = '$dayName، ${h.hDay} $monthName ${h.hYear} هـ';
    } catch (_) {}

    // Build expanded timetable of the target day's prayer times (today's, or tomorrow's after Isha)
    String expandedSchedule = '';
    try {
      final fTime = NotificationServices.formatPrayerTime(schedulePrayers.fajr);
      final sTime = NotificationServices.formatPrayerTime(schedulePrayers.sunrise);
      final dTime = NotificationServices.formatPrayerTime(schedulePrayers.dhuhr);
      final aTime = NotificationServices.formatPrayerTime(schedulePrayers.asr);
      final mTime = NotificationServices.formatPrayerTime(schedulePrayers.maghrib);
      final iTime = NotificationServices.formatPrayerTime(schedulePrayers.isha);

      String pMark(String name) => (name == displayPrayerName) ? '◀ ' : '   ';

      expandedSchedule = [
        '${pMark('الفجر')}الفجر: $fTime  •  ${pMark('الشروق')}الشروق: $sTime',
        '${pMark('الظهر')}الظهر: $dTime  •  ${pMark('العصر')}العصر: $aTime',
        '${pMark('المغرب')}المغرب: $mTime  •  ${pMark('العشاء')}العشاء: $iTime',
      ].join('\n');
    } catch (_) {}

    await NotificationServices.showPersistentPrayerNotification(
      prayerName: displayPrayerName,
      prayerTime: displayPrayerTime,
      isNegativeCounter: isNegativeCounter,
      hijriDate: hijriString,
      expandedSchedule: expandedSchedule,
      progressPercent: progressPercent,
      showProgressBar: false,
    );
  }

  Future<void> rescheduleAfterAlarm(int id) async {
    await scheduleUpcomingPrayers(null);
  }

  Future<void> cancelPrayerAlarm(int baseId) async {
    try {
      final normalizedBase = basePrayerId(baseId);
      for (int day = 0; day < 10; day++) {
        await AndroidAlarmManager.cancel((day * 100) + normalizedBase);
        await AndroidAlarmManager.cancel((day * 100) + normalizedBase + 1000);
        await AndroidAlarmManager.cancel((day * 100) + normalizedBase + 2000);
        await AndroidAlarmManager.cancel((day * 100) + normalizedBase + 2100);
      }
      // Rebuild native schedule so only the remaining enabled prayers stay scheduled
      await scheduleUpcomingPrayers(null);
    } catch (e) {
      debugPrint('Error canceling prayer alarm: $e');
    }
  }

  Future<void> cancelAllPrayerAlarms() async {
    for (final baseId in prayerNameToId.values) {
      await cancelPrayerAlarm(baseId);
    }
    for (int day = 0; day < 10; day++) {
      try {
        await AndroidAlarmManager.cancel((day * 100) + 2006);
      } catch (_) {}
    }
    try {
      const channel = MethodChannel('com.example.alhuda/adhan');
      await channel.invokeMethod('cancelNativeAlarms');
    } catch (_) {}
  }
}
