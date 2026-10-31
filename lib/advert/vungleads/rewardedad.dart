import 'package:flutter/material.dart';
import 'package:hx_liftoff_ads/hx_liftoff_ads.dart';

import '../../model/advertresponse.dart';
import '../event_reporter.dart';

class VungleRewardedAdManager {
  final List<String> placementIds;
  final EventReporter _reporter;
  final String _adType;

  RewardedAd? _loadedAd;
  bool _isLoading = false;

  VungleRewardedAdManager(this.placementIds, this._reporter, {String adType = 'Vungle_Rewarded'})
      : _adType = adType;

  bool get hasAds => _loadedAd != null && _loadedAd!.isLoaded;

  Future<void> loadNextAd({Map<String, String>? customData}) async {
    if (_isLoading || placementIds.isEmpty || hasAds) return;
    _isLoading = true;

    final placementId = placementIds.first;
    final userId = customData?['user_id'] ?? customData?['username'] ?? customData?['userId'];
    debugPrint('Loading Vungle Rewarded ad ($_adType) for placement: $placementId, userId: $userId');

    try {
      final ad = await RewardedAd.load(
        placementId: placementId,
        userId: userId,
      );
      _loadedAd = ad;
      _isLoading = false;
      debugPrint('Vungle Rewarded ad loaded successfully ($_adType): $placementId');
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
    if (!hasAds) {
      loadNextAd(customData: customData);
      debugPrint('Warning: attempt to show Vungle Rewarded ad before loaded.');
      return Advertresponse.defaults(provider: 'Vungle');
    }

    final currentAd = _loadedAd!;
    final placementId = currentAd.placementId;
    _loadedAd = null;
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
          loadNextAd();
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
          loadNextAd();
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
