// Android: shows and ends the native incoming-call screen.
import 'dart:async';
import 'dart:io';


import '../../callora.dart';
import '../integration/entities/entities.dart';

import '../call_session_store.dart';
import '../integration/flutter_callkit_incoming.dart';
import 'incoming_dedupe.dart';
import 'call_event_data.dart';

class CallingKitService {
  static final CallingKitService _instance = CallingKitService._internal();

  factory CallingKitService() {
    return _instance;
  }

  CallingKitService._internal();

  /// Builds the [CallKitParams] used by [showCallkitIncoming], reading the
  /// language and branding saved in [CallSessionStore] when the app is closed.
  static Future<CallKitParams> buildCallKitParams(
    Map<String, dynamic> notificationData,
  ) async {
    final savedLanguage = await CallSessionStore.loadLanguage();
    final savedBranding = await CallSessionStore.loadBranding();
    final activeBranding = CallBranding.current;

    final resolvedAppName =
        (savedBranding != null && savedBranding.appName.isNotEmpty)
            ? savedBranding.appName
            : (activeBranding.appName.isNotEmpty
                ? activeBranding.appName
                : CallLabels.current.appName);

    final labels = savedLanguage == null
        ? CallLabels.current.withAppName(
            CallLabels.current.appName.isNotEmpty
                ? CallLabels.current.appName
                : resolvedAppName,
          )
        : CallLabels.forLanguage(savedLanguage, appName: resolvedAppName);

    final resolvedLogoUrl = savedBranding?.logoUrl ?? activeBranding.logoUrl;
    final resolvedLogoAsset =
        savedBranding?.logoAsset ?? activeBranding.logoAsset;
    final callerPhoto = CallPhotoCheck.showCallPhotos
        ? callerImageFromData(notificationData)
        : null;
    final avatar = (callerPhoto != null && callerPhoto.isNotEmpty)
        ? callerPhoto
        : (resolvedLogoUrl != null && resolvedLogoUrl.isNotEmpty
            ? (CallPhotoCheck.urlResolver?.call(resolvedLogoUrl) ??
                resolvedLogoUrl)
            : '');

    final accentInt = savedBranding?.accentColorValue ??
        activeBranding.accentColor?.toARGB32();
    final actionHex = accentInt != null
        ? '#${(accentInt & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}'
        : '#2F5BEA';

    final extra = <String, dynamic>{
      ...notificationData,
      if (labels.appName.isNotEmpty) 'appName': labels.appName,
      if (resolvedLogoUrl != null && resolvedLogoUrl.isNotEmpty)
        'logoUrl': resolvedLogoUrl,
      if (resolvedLogoAsset != null && resolvedLogoAsset.isNotEmpty)
        'logoAsset': resolvedLogoAsset,
    };

    return CallKitParams(
      id: notificationData['callId'],
      nameCaller: notificationData['callerName'] ?? labels.unknownCaller,
      appName: labels.appName,
      // Caller photo if available, otherwise saved branding logo URL or empty.
      avatar: avatar,
      handle: labels.incomingCall,
      normalHandle: 1,
      type: notificationData['callType'] == 'video' ? 1 : 0,
      duration: 30000,
      textAccept: labels.accept,
      textDecline: labels.decline,
      missedCallNotification: NotificationParams(
        showNotification: true,
        isShowCallback: false,
        subtitle: labels.missedCall,
      ),
      headers: avatar.isNotEmpty ? CallPhotoCheck.headersFor(avatar) : null,
      extra: extra,
      android: AndroidParams(
        isCustomNotification: false,
        isShowLogo: true,
        incomingCallNotificationChannelName: 'Incoming Call',
        isCustomSmallExNotification: false,
        isShowFullLockedScreen: true,
        // The package ships this sound. An app can replace it by putting a
        // file with the same name in its own res/raw.
        ringtonePath: 'callora_ringtone',
        backgroundUrl: resolvedLogoAsset ?? '',
        actionColor: actionHex,
        textColor: '#ffffff',
        isImportant: true,
        missedCallNotificationChannelName: 'Missed Call',
      ),
      ios: IOSParams(
        iconName: _iosIconNameFromAsset(resolvedLogoAsset),
        supportsVideo: true,
        maximumCallGroups: 2,
        maximumCallsPerCallGroup: 1,
        audioSessionMode: 'default',
        audioSessionActive: true,
        audioSessionPreferredSampleRate: 44100.0,
        audioSessionPreferredIOBufferDuration: 0.005,
        supportsDTMF: true,
        supportsHolding: true,
        supportsGrouping: false,
        supportsUngrouping: false,
        ringtonePath: 'incoming_call',
        configureAudioSession: false,
      ),
    );
  }

  static String _iosIconNameFromAsset(String? logoAsset) {
    if (logoAsset == null || logoAsset.isEmpty) return 'AppIcon';
    // When a bare asset-catalog name (e.g. "call_icon") is passed, forward it;
    // Flutter asset paths ("assets/...") are handled by CalloraPlugin
    // via FlutterDartProject lookup, keeping "AppIcon" as the catalog fallback.
    if (!logoAsset.contains('/') && !logoAsset.contains('.')) {
      return logoAsset;
    }
    return 'AppIcon';
  }

  static Future<void> showCallkitIncoming(
      Map<String, dynamic> notificationData) async {
    // The app is open and already rings this call on its Flutter screen.
    if (wasIncomingSeen('screen', notificationData['callId'])) return;
    if (isDuplicateIncoming('callkit', notificationData['callId'])) return;
    // The app that opens later is another isolate and cannot see the check
    // above: leave a trace it can read so it does not open its own ring page.
    await CallSessionStore.markRang(notificationData['callId']);
    final params = await buildCallKitParams(notificationData);
    await FlutterCallkitIncoming.showCallkitIncoming(params);
  }

  static Future<void> endCall(String callUUID) async {
    if (!Platform.isIOS) {
      await FlutterCallkitIncoming.endCall(callUUID);
    }
  }
}
