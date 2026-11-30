import 'package:flutter/material.dart';
import 'package:hx_liftoff_ads/hx_liftoff_ads.dart';

import '../../model/advertresponse.dart';
import '../event_reporter.dart';

class VungleRewardedAdManager {
  final List<String> placementIds;
  final EventReporter _reporter;
  final String _adType;

  RewardedAd? _loadedAd;
  String? _loadedUserId;
  Map<String, String>? _lastCustomData;
  bool _isLoading = false;

  VungleRewardedAdManager(this.placementIds, this._reporter, {String adType = 'Vungle_Rewarded'})
      : _adType = adType;

  bool get hasAds => _loadedAd != null && _loadedAd!.isLoaded;

  bool hasAdsForUser(String? userId) {
    if (!hasAds) return false;
    if (userId != null && userId.isNotEmpty && _loadedUserId != userId) {
      return false;
    }
    return true;
  }

  String? _extractUserId(Map<String, String>? customData) {
    if (customData == null || customData.isEmpty) return null;
    final explicitKeys = ['user_id', 'userId', 'username', 'user', 'id', 'uid', 'customer_id', 'client_id', 'account_id', 'account'];
    for (final key in explicitKeys) {
      if (customData.containsKey(key) && customData[key] != null && customData[key]!.isNotEmpty) {
        return customData[key];
      }
    }
    for (final value in customData.values) {
      if (value.isNotEmpty) return value;
    }
    return null;
  }

  Future<void> loadNextAd({Map<String, String>? customData}) async {
    if (customData != null && customData.isNotEmpty) {
      _lastCustomData = customData;
    }
    final effectiveCustomData = customData ?? _lastCustomData;
    final userId = _extractUserId(effectiveCustomData);

    if (hasAds && _loadedUserId == userId && userId != null) return;
    if (_isLoading || placementIds.isEmpty) return;

    // If an ad was loaded with null userId or different userId, dispose it to load with the new userId
    if (hasAds && userId != null && _loadedUserId != userId) {
      _loadedAd?.dispose();
      _loadedAd = null;
      _loadedUserId = null;
    }

    if (hasAds) return;

    _isLoading = true;

    final placementId = placementIds.first;
    debugPrint('Loading Vungle Rewarded ad ($_adType) for placement: $placementId with userId: $userId');

    try {
      final ad = await RewardedAd.load(
        placementId: placementId,
        userId: userId,
      );
      _loadedAd = ad;
      _loadedUserId = userId;
      _isLoading = false;
      debugPrint('Vungle Rewarded ad loaded successfully ($_adType): $placementId with userId: $userId');
    } catch (e) {
      _isLoading = false;
      debugPrint('Vungle Rewarded ad failed to load ($_adType: $placementId): $e');
      _reporter.reportEvent(
        event: AdEvent.failed,
        adProvider: 'Vungle',
        adType: _adType,
        placementId: placementId,
        errorMessage: e.toString(),
      );
    }
  }

  Advertresponse showAd(Function? onRewarded, Function? onClicked, {Function? onAdDismissed, Map<String, String>? customData}) {
    if (customData != null && customData.isNotEmpty) {
      _lastCustomData = customData;
    }

    final targetUserId = _extractUserId(customData ?? _lastCustomData);

    // If a targetUserId is supplied for S2S callback, but current loaded ad has no/different userId, force reload
    if (targetUserId != null && _loadedUserId != targetUserId) {
      if (_loadedAd != null) {
        _loadedAd!.dispose();
        _loadedAd = null;
      }
      _loadedUserId = null;
      loadNextAd(customData: customData ?? _lastCustomData);
      debugPrint('Reloading Vungle Rewarded ad for S2S callback with userId: $targetUserId');
      return Advertresponse.defaults(provider: 'Vungle');
    }

    if (!hasAds) {
      loadNextAd(customData: customData ?? _lastCustomData);
      debugPrint('Warning: attempt to show Vungle Rewarded ad before loaded.');
      return Advertresponse.defaults(provider: 'Vungle');
    }

    final currentAd = _loadedAd!;
    final placementId = currentAd.placementId;
    _loadedAd = null;
    _loadedUserId = null;

    currentAd.listener = FullscreenAdListener(
      onShown: () {
        debugPrint('Vungle Rewarded ad shown ($_adType): $placementId');
        _reporter.reportEvent(
          event: AdEvent.displayed,
          adProvider: 'Vungle',
          adType: _adType,
          placementId: placementId,
        );
      },
      onClicked: () {
        debugPrint('Vungle Rewarded ad clicked ($_adType): $placementId');
        _reporter.reportEvent(
          event: AdEvent.clicked,
          adProvider: 'Vungle',
          adType: _adType,
          placementId: placementId,
        );
        if (onClicked != null) onClicked();
      },
      onClosed: () {
        debugPrint('Vungle Rewarded ad closed ($_adType): $placementId');
        _loadedAd = null;
        loadNextAd(customData: _lastCustomData);
        if (onAdDismissed != null) {
          onAdDismissed();
        }
        if (onRewarded != null) {
          _invokeOnRewarded(onRewarded, 'Vungle');
        }
      },
      onFailedToShow: (error) {
        debugPrint('Vungle Rewarded ad failed to show ($_adType: $placementId): ${error.message}');
        _reporter.reportEvent(
          event: AdEvent.failed,
          adProvider: 'Vungle',
          adType: _adType,
          placementId: placementId,
          errorMessage: error.message,
        );
        _loadedAd = null;
        loadNextAd(customData: _lastCustomData);
      },
    );

    debugPrint('Showing Vungle Rewarded ad ($_adType)');
    currentAd.show().catchError((e) {
      debugPrint('Error showing Vungle Rewarded ad ($_adType): $e');
    });

    return Advertresponse.showing(provider: 'Vungle');
  }
}

void _invokeOnRewarded(Function? callback, [dynamic provider]) {
  if (callback == null) return;
  if (provider is String) {
    if (callback is void Function(String?)) {
      callback(provider);
      return;
    }
    if (callback is void Function(String)) {
      callback(provider);
      return;
    }
    if (callback is void Function(Advertresponse)) {
      callback(Advertresponse.loaded(provider: provider));
      return;
    }
  } else if (provider is Advertresponse) {
    if (callback is void Function(Advertresponse)) {
      callback(provider);
      return;
    }
    if (callback is void Function(String?)) {
      callback(provider.provider);
      return;
    }
    if (callback is void Function(String)) {
      callback(provider.provider ?? '');
      return;
    }
  }

  if (callback is void Function()) {
    callback();
    return;
  }

  try {
    (callback as dynamic)(provider);
  } catch (_) {
    try {
      (callback as dynamic)();
    } catch (_) {}
  }
}
