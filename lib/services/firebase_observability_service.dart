import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

/// Centralizes privacy-conscious Analytics events and Remote Config values.
///
/// Do not add journal text, mood scores, emotion labels, email addresses,
/// or account IDs to Analytics events.
class FirebaseObservabilityService {
  FirebaseObservabilityService._();

  static final FirebaseObservabilityService instance =
      FirebaseObservabilityService._();

  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;
  final FirebaseRemoteConfig _remoteConfig = FirebaseRemoteConfig.instance;

  bool get reflectivePromptsEnabled =>
      _remoteConfig.getBool('reflective_prompts_enabled');

  String get homeGreeting {
    final configured = _remoteConfig.getString('home_greeting').trim();
    return configured.isEmpty ? 'Take a moment.' : configured;
  }

  Future<void> initialize() async {
    try {
      await _remoteConfig.setDefaults(const {
        'reflective_prompts_enabled': true,
        'home_greeting': 'Take a moment.',
      });

      await _remoteConfig.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 10),
          minimumFetchInterval: kDebugMode
              ? const Duration(minutes: 1)
              : const Duration(hours: 1),
        ),
      );

      await _remoteConfig.fetchAndActivate();
    } catch (error, stack) {
      // The app remains usable with in-app defaults if the remote fetch fails.
      debugPrint('Remote Config initialization failed: $error');
      try {
        await FirebaseCrashlytics.instance.recordError(
          error,
          stack,
          reason: 'Remote Config initialization failed; defaults remain active',
        );
      } catch (crashlyticsError) {
        debugPrint('Could not report Remote Config issue: $crashlyticsError');
      }
    }
  }

  Future<void> logScreenView(String screenName) async {
    try {
      await _analytics.logScreenView(
        screenName: screenName,
        screenClass: screenName,
      );
    } catch (error) {
      debugPrint('Analytics screen-view event failed: $error');
    }
  }

  // Generic event names avoid sending the type or content of a wellness record.
  Future<void> logContentSaved() => _logEvent('content_saved');

  Future<void> logContentDeleted() => _logEvent('content_deleted');

  Future<void> logCheckInCompleted() => _logEvent('checkin_completed');

  Future<void> _logEvent(String eventName) async {
    try {
      await _analytics.logEvent(name: eventName);
    } catch (error) {
      debugPrint('Analytics event "$eventName" failed: $error');
    }
  }
}
