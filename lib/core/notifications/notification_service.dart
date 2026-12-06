import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/business_categories.dart';
import '../supabase/supabase_provider.dart';

/// Firebase (FCM + Crashlytics) başlatma ve topic tabanlı bildirim yönetimi.
///
/// - `google-services.json` eklenmediğinde uygulama çökmez; servis pasif modda çalışır.
/// - Abonelikler cihazda ve giriş gerektirmeden `{city_id}_{type}` topic'leriyle yönetilir.
/// - Android 13+ bildirim izni ilk açılışta değil, kullanıcı bir tercihi açtığında istenir.
class NotificationService {
  NotificationService(this._prefs);

  static const String _prefPrefix = 'notif_topic_enabled_';

  final SharedPreferences _prefs;
  final StreamController<String> _postTapController =
      StreamController<String>.broadcast();

  bool _firebaseAvailable = false;
  bool get isAvailable => _firebaseAvailable;

  /// Bildirime tıklandığında payload'dan çıkan `post_id` akışı.
  Stream<String> get postTapStream => _postTapController.stream;

  /// Uygulama başlangıcında Firebase'i güvenle başlatır.
  /// Yapılandırma dosyası eksikse hata fırlatmaz.
  Future<void> initializeFirebase() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _firebaseAvailable = true;

      if (!kIsWeb) {
        FlutterError.onError = (details) {
          FlutterError.presentError(details);
          FirebaseCrashlytics.instance.recordFlutterFatalError(details);
        };
        PlatformDispatcher.instance.onError = (error, stack) {
          FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
          return true;
        };
      }

      // Uygulama kapalıyken bildirime tıklanarak açıldıysa post_id yakala.
      final initialMessage =
          await FirebaseMessaging.instance.getInitialMessage();
      _emitPostIdFromMessage(initialMessage);

      // Uygulama arka plandayken bildirime tıklandıysa post_id yakala.
      FirebaseMessaging.onMessageOpenedApp.listen(_emitPostIdFromMessage);
    } catch (e) {
      _firebaseAvailable = false;
      debugPrint(
        'Firebase yapılandırması bulunamadı; FCM ve Crashlytics pasif: $e',
      );
    }
  }

  void _emitPostIdFromMessage(RemoteMessage? message) {
    final postId = message?.data['post_id'];
    if (postId is String && postId.isNotEmpty) {
      _postTapController.add(postId);
    }
  }

  String _prefKey(PostType type) => '$_prefPrefix${type.value}';

  String _topicName(String cityId, PostType type) => '${cityId}_${type.value}';

  bool isTopicEnabled(PostType type) => _prefs.getBool(_prefKey(type)) ?? false;

  Map<PostType, bool> getAllPreferences() {
    return {
      for (final type in PostType.values) type: isTopicEnabled(type),
    };
  }

  /// Kullanıcı bir kategori bildirimini açtığında/kapattığında çağrılır.
  /// Açılırken bildirim izni istenir; reddedilirse `false` döner.
  Future<bool> setTopicEnabled({
    required String? cityId,
    required PostType type,
    required bool enabled,
  }) async {
    if (!enabled) {
      await _prefs.setBool(_prefKey(type), false);
      if (_firebaseAvailable && cityId != null && cityId.isNotEmpty) {
        await _safeUnsubscribe(_topicName(cityId, type));
      }
      return true;
    }

    if (!_firebaseAvailable) {
      await _prefs.setBool(_prefKey(type), true);
      return true;
    }

    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    final granted =
        settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;

    if (!granted) {
      await _prefs.setBool(_prefKey(type), false);
      return false;
    }

    await _prefs.setBool(_prefKey(type), true);
    if (cityId != null && cityId.isNotEmpty) {
      await _safeSubscribe(_topicName(cityId, type));
    }
    return true;
  }

  /// Kullanıcı şehir değiştirdiğinde eski şehrin topic'lerinden çıkıp
  /// etkin tercihler için yeni şehrin topic'lerine abone olur.
  Future<void> syncCityChange({
    required String? oldCityId,
    required String newCityId,
  }) async {
    if (!_firebaseAvailable || oldCityId == newCityId) return;

    for (final type in PostType.values) {
      if (oldCityId != null && oldCityId.isNotEmpty) {
        await _safeUnsubscribe(_topicName(oldCityId, type));
      }
      if (isTopicEnabled(type)) {
        await _safeSubscribe(_topicName(newCityId, type));
      }
    }
  }

  /// İlk kez ilan kaydedildiğinde kullanıcı hiç bildirim açmamışsa izin sorma fırsatı.
  Future<void> maybePromptPermissionOnFirstSave({
    required String? cityId,
  }) async {
    if (!_firebaseAvailable) return;
    const promptedKey = 'notif_prompted_on_save';
    if (_prefs.getBool(promptedKey) ?? false) return;
    await _prefs.setBool(promptedKey, true);

    final settings = await FirebaseMessaging.instance.getNotificationSettings();
    if (settings.authorizationStatus == AuthorizationStatus.notDetermined) {
      await FirebaseMessaging.instance.requestPermission();
    }
  }

  Future<void> _safeSubscribe(String topic) async {
    try {
      await FirebaseMessaging.instance.subscribeToTopic(topic);
    } catch (e) {
      debugPrint('FCM topic aboneliği başarısız ($topic): $e');
    }
  }

  Future<void> _safeUnsubscribe(String topic) async {
    try {
      await FirebaseMessaging.instance.unsubscribeFromTopic(topic);
    } catch (e) {
      debugPrint('FCM topic çıkışı başarısız ($topic): $e');
    }
  }

  void dispose() {
    _postTapController.close();
  }
}

final notificationServiceProvider = Provider<NotificationService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final service = NotificationService(prefs);
  ref.onDispose(service.dispose);
  return service;
});

/// Bildirim tercihlerinin UI state yönetimi.
class NotificationPrefsNotifier extends Notifier<Map<PostType, bool>> {
  @override
  Map<PostType, bool> build() {
    return ref.watch(notificationServiceProvider).getAllPreferences();
  }

  Future<bool> toggle({
    required String? cityId,
    required PostType type,
    required bool enabled,
  }) async {
    final service = ref.read(notificationServiceProvider);
    final ok = await service.setTopicEnabled(
      cityId: cityId,
      type: type,
      enabled: enabled,
    );
    state = service.getAllPreferences();
    return ok;
  }
}

final notificationPrefsProvider =
    NotifierProvider<NotificationPrefsNotifier, Map<PostType, bool>>(
  NotificationPrefsNotifier.new,
);
