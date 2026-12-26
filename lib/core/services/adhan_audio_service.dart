import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui';
import 'package:alhuda/core/constants/app_constants.dart';
import 'package:alhuda/core/services/notification_services.dart';
import 'package:alhuda/core/services/prayer_scheduler_service.dart';
import 'package:alhuda/features/prayer_times/data/models/adhan_model.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

class AdhanAudioService extends ChangeNotifier {
  static final AdhanAudioService _instance = AdhanAudioService._internal();

  factory AdhanAudioService() => _instance;
  static AdhanAudioService get instance => _instance;

  static const MethodChannel _channel =
      MethodChannel('com.example.alhuda/adhan');

  final AudioPlayer _player = AudioPlayer();

  AdhanSound _selectedSound = AdhanData.defaultAdhan;
  AdhanSound? _currentPlayingSound;
  String _currentPrayerName = '';
  int _currentNotificationId = NotificationServices.persistentNotificationId;
  PlayerState _playerState = PlayerState.stopped;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _adhanVolume = AppConstants.defaultVolume;
  double _prePrayerVolume = AppConstants.defaultVolume;
  bool _isPersistentNotificationEnabled = true;
  bool _isPrePrayerAlertEnabled = true;
  bool _isAlarmMode = true;
  int _prePrayerMinutes = 15;

  final Map<String, bool> _prayerAlerts = {
    'الفجر': true,
    'الشروق': false,
    'الظهر': true,
    'العصر': true,
    'المغرب': true,
    'العشاء': true,
  };

  final Map<String, bool> _prePrayerAlerts = {
    'الفجر': true,
    'الشروق': false,
    'الظهر': true,
    'العصر': true,
    'المغرب': true,
    'العشاء': true,
  };

  StreamSubscription? _stateSubscription;
  StreamSubscription? _posSubscription;
  StreamSubscription? _durSubscription;
  StreamSubscription? _completeSubscription;
  ReceivePort? _controlPort;
  Future<void> _saveQueue = Future.value();

  AdhanAudioService._internal() {
    _initListeners();
  }

  Future<void> init() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/alhuda_adhan_settings.json');
      if (await file.exists()) {
        final content = await file.readAsString();
        final data = jsonDecode(content) as Map<String, dynamic>;
        if (data['selectedSoundId'] != null) {
          final soundId = data['selectedSoundId'] as String;
          _selectedSound = AdhanData.availableSounds.firstWhere(
            (s) => s.id == soundId,
            orElse: () => AdhanData.defaultAdhan,
          );
        }
        if (data['prayerAlerts'] != null) {
          final alerts = Map<String, dynamic>.from(data['prayerAlerts']);
          for (final entry in alerts.entries) {
            if (entry.key != 'الشروق') {
              _prayerAlerts[entry.key] = entry.value as bool;
            }
          }
          _prayerAlerts['الشروق'] = false;
        }
        if (data['isAlarmMode'] != null) {
          _isAlarmMode = data['isAlarmMode'] as bool;
        }
        if (data['adhanVolume'] != null) {
          _adhanVolume = (data['adhanVolume'] as num).toDouble().clamp(0.1, 1.0);
        }
        if (data['prePrayerVolume'] != null) {
          _prePrayerVolume =
              (data['prePrayerVolume'] as num).toDouble().clamp(0.1, 1.0);
        }
        if (data['isPersistentNotificationEnabled'] != null) {
          _isPersistentNotificationEnabled =
              data['isPersistentNotificationEnabled'] as bool;
        }
        if (data['isPrePrayerAlertEnabled'] != null) {
          _isPrePrayerAlertEnabled = data['isPrePrayerAlertEnabled'] as bool;
        }
        if (data['prePrayerMinutes'] != null) {
          _prePrayerMinutes = (data['prePrayerMinutes'] as num).toInt();
        }
        if (data['prePrayerAlerts'] != null) {
          final alerts = Map<String, dynamic>.from(data['prePrayerAlerts']);
          for (final entry in alerts.entries) {
            if (entry.key != 'الشروق') {
              _prePrayerAlerts[entry.key] = entry.value as bool;
            }
          }
          _prePrayerAlerts['الشروق'] = false;
        }
        notifyListeners();
      }
      try {
        final stoppedNatively =
            await _channel.invokeMethod<bool>('consumeNativePersistentStopped') ??
                false;
        if (stoppedNatively) {
          _isPersistentNotificationEnabled = false;
          await _saveSettings();
          notifyListeners();
        }
        await _channel.invokeMethod('setPersistentNotificationEnabled', {
          'enabled': _isPersistentNotificationEnabled,
        });
      } catch (_) {}
    } catch (e) {
      debugPrint('Error loading adhan settings: $e');
    }
  }

  Future<void> _saveSettings() {
    _saveQueue = _saveQueue.catchError((_) {}).then((_) async {
      try {
        final dir = await getApplicationDocumentsDirectory();
        final file = File('${dir.path}/alhuda_adhan_settings.json');
        final data = {
          'selectedSoundId': _selectedSound.id,
          'prayerAlerts': _prayerAlerts,
          'adhanVolume': _adhanVolume,
          'prePrayerVolume': _prePrayerVolume,
          'isAlarmMode': _isAlarmMode,
          'isPersistentNotificationEnabled': _isPersistentNotificationEnabled,
          'isPrePrayerAlertEnabled': _isPrePrayerAlertEnabled,
          'prePrayerMinutes': _prePrayerMinutes,
          'prePrayerAlerts': _prePrayerAlerts,
        };
        await file.writeAsString(jsonEncode(data), flush: true);
      } catch (e) {
        debugPrint('Error saving adhan settings: $e');
      }
    });
    return _saveQueue;
  }

  void _initListeners() {
    _channel.setMethodCallHandler(_handleMethodCall);

    _setupControlPort();

    HardwareKeyboard.instance.addHandler(_handleKeyEvent);

    _stateSubscription = _player.onPlayerStateChanged.listen((state) {
      _playerState = state;
      notifyListeners();
    });

    _posSubscription = _player.onPositionChanged.listen((pos) {
      _position = pos;
      notifyListeners();
    });

    _durSubscription = _player.onDurationChanged.listen((dur) {
      _duration = dur;
      notifyListeners();
    });

    _completeSubscription = _player.onPlayerComplete.listen((_) {
      _currentPlayingSound = null;
      _currentPrayerName = '';
      _playerState = PlayerState.completed;
      _position = Duration.zero;
      _stopMonitoring();
      _restoreNativeAlarmVolume();
      NotificationServices.cancelAdhanNotification(id: _currentNotificationId);
      if (_isPersistentNotificationEnabled) {
        PrayerSchedulerService().updatePersistentPrayerNotification();
      }
      notifyListeners();
    });
  }

  void _setupControlPort() {
    try {
      _controlPort?.close();
      _controlPort = ReceivePort();
      IsolateNameServer.removePortNameMapping(NotificationServices.adhanControlPort);
      IsolateNameServer.registerPortWithName(
        _controlPort!.sendPort,
        NotificationServices.adhanControlPort,
      );

      _controlPort!.listen((message) async {
        if (message == 'stop') {
          await stop();
        } else if (message == 'pause') {
          await pause();
        } else if (message == 'resume') {
          await resume();
        }
      });
    } catch (e) {
      debugPrint('Error setting up adhan control port: $e');
    }
  }

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    if (call.method == 'stopAdhan') {
      await stop(fromNative: true);
    } else if (call.method == 'pauseAdhan') {
      await pause();
    } else if (call.method == 'resumeAdhan') {
      await resume();
    } else if (call.method == 'onPersistentNotificationUpdate') {
      if (_isPersistentNotificationEnabled) {
        DateTime? minAfter;
        if (call.arguments is Map) {
          final millis =
              (call.arguments['minAfterMillis'] as num?)?.toInt() ?? 0;
          if (millis > 0) {
            minAfter = DateTime.fromMillisecondsSinceEpoch(millis);
          }
        }
        await PrayerSchedulerService().updatePersistentPrayerNotification(
          minAfterTime: minAfter,
        );
      }
    } else if (call.method == 'onPersistentNotificationStopped') {
      _isPersistentNotificationEnabled = false;
      await _saveSettings();
      try {
        await _channel.invokeMethod('setPersistentNotificationEnabled', {
          'enabled': false,
        });
      } catch (_) {}
      notifyListeners();
    }
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent) {
      final key = event.logicalKey;
      if (key == LogicalKeyboardKey.audioVolumeUp ||
          key == LogicalKeyboardKey.audioVolumeDown ||
          key == LogicalKeyboardKey.audioVolumeMute) {
        // Only stop if an actual prayer alarm is ringing (never during in-app preview)
        if (_currentPrayerName.isNotEmpty && isPlaying) {
          debugPrint('AdhanAudioService: Hardware volume key pressed - stopping Adhan');
          stop();
          return true; // Consume key event to stop playback
        }
      }
    }
    return false;
  }

  Future<void> _startMonitoring() async {
    try {
      await _channel.invokeMethod('startAdhanMonitoring');
    } catch (_) {}
  }

  Future<void> _stopMonitoring() async {
    try {
      await _channel.invokeMethod('stopAdhanMonitoring');
    } catch (_) {}
  }

  Future<double> _applyNativeAdhanVolume() async {
    try {
      final res = await _channel.invokeMethod<dynamic>('setAdhanVolume', {
        'volume': _adhanVolume,
      });
      if (res is num) return res.toDouble().clamp(0.1, 1.0);
    } catch (_) {}
    return _adhanVolume;
  }

  Future<double> _applyNativePrePrayerVolume() async {
    try {
      final res = await _channel.invokeMethod<dynamic>('setAdhanVolume', {
        'volume': _prePrayerVolume,
      });
      if (res is num) return res.toDouble().clamp(0.1, 1.0);
    } catch (_) {}
    return _prePrayerVolume;
  }

  Future<void> _applyAndSyncInAppAlarmVolume() async {
    final pv = await _applyNativeAdhanVolume();
    if (isPlaying && _currentPrayerName.isNotEmpty) {
      await _player.setVolume(pv);
    }
  }

  Future<void> _updateLiveNativeAdhanVolumeIfPlaying() async {
    try {
      await _channel.invokeMethod<dynamic>('updateLiveAdhanVolume', {
        'volume': _adhanVolume,
      });
    } catch (_) {}
  }

  @visibleForTesting
  static double computePreviewGain(double volume) {
    final clamped = volume.clamp(0.1, 1.0);
    return math.pow(clamped, 1.75).toDouble().clamp(0.015, 1.0);
  }

  Future<void> _restoreNativeAlarmVolume() async {
    try {
      await _channel.invokeMethod('restoreAlarmVolume');
    } catch (_) {}
  }

  AdhanSound get selectedSound => _selectedSound;
  AdhanSound? get currentPlayingSound => _currentPlayingSound;
  PlayerState get playerState => _playerState;
  Duration get position => _position;
  Duration get duration => _duration;
  bool get isPlaying => _playerState == PlayerState.playing;
  double get adhanVolume => _adhanVolume;
  double get prePrayerVolume => _prePrayerVolume;
  Map<String, bool> get prayerAlerts => Map.unmodifiable(_prayerAlerts);

  void setAdhanVolume(double volume, {bool reschedule = true}) {
    _adhanVolume = volume.clamp(0.1, 1.0);
    if (isPlaying || _currentPlayingSound != null) {
      if (_currentPrayerName.isNotEmpty) {
        unawaited(_applyAndSyncInAppAlarmVolume());
      } else {
        _player.setVolume(computePreviewGain(_adhanVolume));
      }
    } else {
      unawaited(_updateLiveNativeAdhanVolumeIfPlaying());
    }
    notifyListeners();
    _saveSettings();
    if (reschedule) {
      PrayerSchedulerService().scheduleUpcomingPrayers(null);
    }
  }

  void setPrePrayerVolume(double volume, {bool reschedule = true}) {
    _prePrayerVolume = volume.clamp(0.1, 1.0);
    notifyListeners();
    _saveSettings();
    if (reschedule) {
      PrayerSchedulerService().scheduleUpcomingPrayers(null);
    }
  }

  bool isPrayerAlertEnabled(String prayerName) {
    if (prayerName == 'الشروق') return false;
    return _prayerAlerts[prayerName] ?? true;
  }

  void togglePrayerAlert(String prayerName, bool enabled) {
    if (prayerName == 'الشروق') return; // Cannot enable sunrise adhan
    _prayerAlerts[prayerName] = enabled;
    notifyListeners();
    _saveSettings();
  }

  bool get isPersistentNotificationEnabled => _isPersistentNotificationEnabled;
  bool get isPrePrayerAlertEnabled => _isPrePrayerAlertEnabled;
  bool get isAlarmMode => _isAlarmMode;
  int get prePrayerMinutes => _prePrayerMinutes;
  Map<String, bool> get prePrayerAlerts => Map.unmodifiable(_prePrayerAlerts);

  Future<void> toggleAlarmMode(bool enabled) async {
    _isAlarmMode = enabled;
    await _saveSettings();
    notifyListeners();
    await PrayerSchedulerService().scheduleUpcomingPrayers(null);
  }

  Future<bool> startNativeAdhanService({
    required String prayerName,
    required String soundId,
    String? rawRes,
    String? title,
    String? muadhin,
    double? volume,
    bool? isAlarmMode,
  }) async {
    try {
      final res = await _channel.invokeMethod<bool>('startAdhanService', {
        'prayerName': prayerName,
        'soundId': soundId,
        'rawRes': rawRes,
        'title': title,
        'muadhin': muadhin,
        'volume': volume ?? _adhanVolume,
        'isAlarmMode': isAlarmMode ?? _isAlarmMode,
      });
      if (res == true) {
        _currentPrayerName = prayerName;
        _playerState = PlayerState.playing;
        notifyListeners();
      }
      return res ?? false;
    } catch (e) {
      debugPrint('Error invoking native startAdhanService: $e');
      return false;
    }
  }

  bool isPrePrayerAlertEnabledFor(String prayerName) {
    if (!_isPrePrayerAlertEnabled) return false;
    if (prayerName == 'الشروق') return false;
    return _prePrayerAlerts[prayerName] ?? true;
  }

  Future<void> togglePersistentNotification(bool enabled) async {
    _isPersistentNotificationEnabled = enabled;
    await _saveSettings();
    notifyListeners();
    try {
      await _channel.invokeMethod('setPersistentNotificationEnabled', {
        'enabled': enabled,
      });
    } catch (_) {}
    if (!enabled) {
      await NotificationServices.cancelPersistentPrayerNotification();
    }
    await PrayerSchedulerService().scheduleUpcomingPrayers(null);
  }

  Future<void> togglePrePrayerAlert(bool enabled) async {
    _isPrePrayerAlertEnabled = enabled;
    await _saveSettings();
    notifyListeners();
    await PrayerSchedulerService().scheduleUpcomingPrayers(null);
  }

  Future<void> setPrePrayerMinutes(int minutes) async {
    _prePrayerMinutes = minutes.clamp(1, 60);
    await _saveSettings();
    notifyListeners();
    await PrayerSchedulerService().scheduleUpcomingPrayers(null);
  }

  Future<void> togglePrayerPreAlert(String prayerName, bool enabled) async {
    if (prayerName == 'الشروق') return;
    _prePrayerAlerts[prayerName] = enabled;
    await _saveSettings();
    notifyListeners();
    await PrayerSchedulerService().scheduleUpcomingPrayers(null);
  }

  Future<void> playPrePrayerAlertVoice({
    required String prayerName,
    int minutesRemaining = 15,
  }) async {
    try {
      final key = NotificationServices.prayerNameToKey(prayerName);
      final assetPath = 'audio/pre_prayer_$key.mp3';

      final voicePlayer = AudioPlayer();
      final completer = Completer<void>();
      StreamSubscription? sub;

      sub = voicePlayer.onPlayerComplete.listen((_) {
        if (!completer.isCompleted) completer.complete();
      });

      await voicePlayer.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: true,
            contentType: AndroidContentType.music,
            usageType: AndroidUsageType.alarm,
            audioFocus: AndroidAudioFocus.gainTransient,
          ),
        ),
      );
      final playerVolume = await _applyNativePrePrayerVolume();
      await voicePlayer.setVolume(playerVolume);
      await voicePlayer.play(AssetSource(assetPath));
      await voicePlayer.setVolume(playerVolume);

      try {
        await completer.future.timeout(
          const Duration(seconds: 5),
          onTimeout: () => voicePlayer.stop(),
        );
      } finally {
        await sub.cancel();
        await voicePlayer.dispose();
        await _restoreNativeAlarmVolume();
      }
    } catch (e) {
      debugPrint('Error playing pre-prayer alert voice: $e');
      await _restoreNativeAlarmVolume();
    }
  }

  Future<void> testPrePrayerAlert({String prayerName = 'الظهر'}) async {
    await playPrePrayerAlertVoice(
      prayerName: prayerName,
      minutesRemaining: _prePrayerMinutes,
    );
  }

  Future<bool> isIgnoringBatteryOptimizations() async {
    try {
      final res = await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations');
      return res ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> requestIgnoreBatteryOptimizations() async {
    try {
      final res = await _channel.invokeMethod<bool>('requestIgnoreBatteryOptimizations');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openAppSettings() async {
    try {
      final res = await _channel.invokeMethod<bool>('openAppSettings');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  void setSelectedAdhan(AdhanSound sound) {
    _selectedSound = sound;
    notifyListeners();
    _saveSettings();
    PrayerSchedulerService().scheduleUpcomingPrayers(null);
  }

  Future<void> play(
    AdhanSound sound, {
    String prayerName = '',
    int notificationId = NotificationServices.persistentNotificationId,
  }) async {
    try {
      _setupControlPort();
      _currentPrayerName = prayerName;
      _currentNotificationId = notificationId;
      final isPreview = prayerName.isEmpty;

      if (_currentPlayingSound?.id == sound.id &&
          _playerState == PlayerState.paused) {
        await resume();
        return;
      }

      await _player.stop();
      _currentPlayingSound = sound;
      _position = Duration.zero;

      await _player.setAudioContext(
        AudioContext(
          android: AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: true,
            contentType: AndroidContentType.music,
            usageType: isPreview ? AndroidUsageType.media : AndroidUsageType.alarm,
            audioFocus: isPreview ? AndroidAudioFocus.gainTransientMayDuck : AndroidAudioFocus.gain,
          ),
        ),
      );

      double playerVolume = computePreviewGain(_adhanVolume);
      if (!isPreview) {
        playerVolume = await _applyNativeAdhanVolume();
      }
      await _player.setVolume(playerVolume);

      if (sound.sourceType == AdhanAudioSourceType.asset) {
        // Remove 'assets/' prefix if present for AssetSource in audioplayers
        final cleanPath = sound.source.startsWith('assets/')
            ? sound.source.substring(7)
            : sound.source;
        await _player.play(AssetSource(cleanPath));
      } else {
        await _player.play(UrlSource(sound.source));
      }
      await _player.setVolume(playerVolume);

      if (!isPreview) {
        await _startMonitoring();
        if (!_isPersistentNotificationEnabled) {
          await NotificationServices.showAdhanControlNotification(
            id: _currentNotificationId,
            prayerName: _currentPrayerName,
            sound: sound,
            isPlaying: true,
            enableFullScreenIntent: false,
          );
        }
      }

      if (_isPersistentNotificationEnabled && _currentPrayerName.isNotEmpty) {
        try {
          await PrayerSchedulerService().updatePersistentPrayerNotification(
            activePrayerName: _currentPrayerName,
          );
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('Error playing Adhan sound: $e');
      _currentPlayingSound = null;
      _playerState = PlayerState.stopped;
      await _restoreNativeAlarmVolume();
      await _stopMonitoring();
      await NotificationServices.cancelAdhanNotification(id: _currentNotificationId);
      if (_isPersistentNotificationEnabled) {
        PrayerSchedulerService().updatePersistentPrayerNotification();
      }
      notifyListeners();
    }
  }

  Future<void> pause() async {
    await _player.pause();
    await _stopMonitoring();
    if (_currentPlayingSound != null && !_isPersistentNotificationEnabled) {
      await NotificationServices.showAdhanControlNotification(
        id: _currentNotificationId,
        prayerName: _currentPrayerName,
        sound: _currentPlayingSound!,
        isPlaying: false,
      );
    }
  }

  Future<void> resume() async {
    double playerVolume = computePreviewGain(_adhanVolume);
    if (_currentPrayerName.isNotEmpty) {
      playerVolume = await _applyNativeAdhanVolume();
    }
    await _player.setVolume(playerVolume);
    await _player.resume();
    await _player.setVolume(playerVolume);
    if (_currentPrayerName.isNotEmpty) {
      await _startMonitoring();
    }
    if (_currentPlayingSound != null && !_isPersistentNotificationEnabled) {
      await NotificationServices.showAdhanControlNotification(
        id: _currentNotificationId,
        prayerName: _currentPrayerName,
        sound: _currentPlayingSound!,
        isPlaying: true,
      );
    }
  }

  Future<bool> isAdhanActive() async {
    if (_playerState == PlayerState.playing) return true;
    try {
      final isPlaying = await _channel.invokeMethod<bool>('isAdhanPlaying');
      return isPlaying ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> stop({bool fromNative = false}) async {
    if (!fromNative) {
      try {
        await _channel.invokeMethod('stopAdhan');
        await _channel.invokeMethod('stopPrePrayerVoice');
      } catch (_) {}
    }
    await _player.stop();
    _currentPlayingSound = null;
    _currentPrayerName = '';
    _playerState = PlayerState.stopped;
    _position = Duration.zero;
    await _restoreNativeAlarmVolume();
    await _stopMonitoring();
    await NotificationServices.cancelAdhanNotification(id: _currentNotificationId);
    try {
      final legacySendPort = IsolateNameServer.lookupPortByName('adhan_stop_port');
      legacySendPort?.send('stop');
    } catch (_) {}
    if (_isPersistentNotificationEnabled) {
      try {
        await PrayerSchedulerService().updatePersistentPrayerNotification();
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> seek(Duration pos) async {
    await _player.seek(pos);
  }

  Future<void> toggle(AdhanSound sound, {String prayerName = ''}) async {
    if (_currentPlayingSound?.id == sound.id && isPlaying) {
      await pause();
    } else {
      await play(sound, prayerName: prayerName);
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    _controlPort?.close();
    IsolateNameServer.removePortNameMapping(NotificationServices.adhanControlPort);
    IsolateNameServer.removePortNameMapping('adhan_stop_port');
    _stateSubscription?.cancel();
    _posSubscription?.cancel();
    _durSubscription?.cancel();
    _completeSubscription?.cancel();
    _player.dispose();
    super.dispose();
  }
}
