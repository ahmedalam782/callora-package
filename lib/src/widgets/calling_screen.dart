import '../services/call_signals.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../callora.dart';
import '../audio_manger.dart';
import '../handle_incoming_call_notification.dart'
    show callIdFromEvent, isEventForCall;
import '../screens/caller_screen/caller_screen.dart';
import '../utils/close_own_route.dart';

class CallScreen extends StatefulWidget {
  const CallScreen({
    super.key,
    required this.callerId,
    required this.receiverId,
    required this.callType,
    required this.receiverName,
    required this.callerTheme,
    this.branding,
    this.receiverImage,
  });

  final String callerId;
  final String receiverId;
  final String receiverName;
  final String callType;
  final CallerTheme? callerTheme;
  final CallBranding? branding;
  final String? receiverImage;

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  final Callora callora = Callora();
  bool isCallCanceled = false;
  bool _isAudioOn = true;
  bool _isSpeakerOn = false;
  Timer? callTimeoutTimer;
  void Function(dynamic)? _onCallEnded;
  String callId = "";
  final AudioManager audioManager = AudioManager();
  bool _accepted = false;

  Future<void> _handleCallAccepted(dynamic raw) async {
    final data =
        raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    debugPrint("[calling] Accepted call: $data");
    // One switch to the call screen, and none after the caller gave up.
    if (_accepted || !mounted || Callora.outgoingCallCancelled) return;
    _accepted = true;
    // The call id from the event, or the one `getRoomId` gave us.
    final acceptedCallId = '${callIdFromEvent(data) ?? callId}';

    // Nothing here may stop the switch to the call screen, so failures are
    // logged, never thrown.
    try {
      Callora.callStatusController.add(CallStatus.accepted);
    } catch (e) {
      debugPrint('[calling] status stream closed: $e');
    }
    callTimeoutTimer?.cancel();
    try {
      // Fully release the ringtone before the call audio starts.
      await audioManager.dispose();
    } catch (e) {
      debugPrint('[calling] ringtone release failed: $e');
    }
    if (kIsWeb) {
      debugPrint("Calling Accepted in web");
      Callora.navigatorKey?.currentState?.pushReplacement(MaterialPageRoute(
        builder: (context) => CallerWebScreen(
          // callora: widget.callora,
          // callType: widget.callType,
          callerId: widget.callerId,
          receiverId: widget.receiverId,
          callId: acceptedCallId,
          receiverName: "${data['receiverName'] ?? widget.receiverName}",
        ),
      ));
    } else {
      debugPrint("Calling Accepted in android");
      Callora.navigatorKey?.currentState?.pushReplacement(MaterialPageRoute(
        builder: (context) => CallerScreen(
          callType: widget.callType,
          callerId: widget.callerId,
          receiverId: widget.receiverId,
          callId: acceptedCallId,
          receiverName: "${data['receiverName'] ?? widget.receiverName}",
          haveMic: true,
          initialAudioOn: _isAudioOn,
          haveSpeaker: _isSpeakerOn,
          callerTheme: widget.callerTheme,
          branding: widget.branding,
          receiverImage: widget.receiverImage,
        ),
      ));
    }
  }

  void startCallTimeout() {
    callTimeoutTimer = Timer(const Duration(seconds: 30), () {
      Callora.outgoingCallCancelled = true;
      CallSignals.endCall(
          receiverId: widget.receiverId,
          callerId: widget.callerId,
          callId: callId);
      closeOwnRoute(context);
    });
  }

  // The caller hears its own tone, not the ringtone of the other phone.
  void startRingtone() {
    audioManager.playRingback();
  }

  void stopRingtone() {
    audioManager.stopRingtone();
  }

  @override
  void initState() {
    super.initState();
    startRingtone();
    Callora.socketService.onMessage('callRejected', (data) {
      if (mounted) {
        stopRingtone();
        closeOwnRoute(context);
      }
      debugPrint("callRejected : $data");
    });

    Callora.socketService.onMessage('callMissed', (data) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          stopRingtone();
          closeOwnRoute(context);
        }
      });
      debugPrint("callMissed : $data");
    });

    Callora.socketService.onMessage('callAccepted', (data) {
      _handleCallAccepted(data);
    });

    // The server ended the call before anyone answered: for example it could
    // not start it (`reason: failed`). Without this the screen rings until the
    // 30 s timeout with nobody being called.
    _onCallEnded = (data) {
      debugPrint('[calling] callEnded while calling: $data');
      if (!mounted || Callora.outgoingCallCancelled) return;
      // A new call replaces the old one, so the old call's end can arrive now:
      // it must not close this call.
      if (!isEventForCall(data, callId)) {
        debugPrint('[calling] callEnded ignored: it is for another call');
        return;
      }
      final reason = data is Map ? '${data['reason'] ?? ''}' : '';
      stopRingtone();
      callTimeoutTimer?.cancel();
      if (CallEndReason.parse(reason) == CallEndReason.failed) {
        Callora.reportError('The call could not be started');
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) closeOwnRoute(context);
      });
    };
    Callora.socketService.onMessage('callEnded', _onCallEnded!);

    Callora.socketService.onMessage('getRoomId', (data) {
      debugPrint("[calling] getRoomId : $data");
      // A plain id, or an object that carries it.
      final id = '${callIdFromEvent(data) ?? ''}';
      if (mounted) {
        setState(() {
          callId = id;
        });
      }

      CallSignals.joinRoom(id);
    });

    startCallTimeout();
  }

  /// The caller gives up before the other side answers. The server must be
  /// told, otherwise the other phone keeps ringing.
  void _cancelCall() {
    Callora.outgoingCallCancelled = true;
    callTimeoutTimer?.cancel();
    stopRingtone();
    CallSignals.endCall(
        receiverId: widget.receiverId,
        callerId: widget.callerId,
        callId: callId);
    if (mounted) closeOwnRoute(context);
  }

  @override
  Widget build(BuildContext context) {
    final view = OutgoingCallView(
      name: widget.receiverName,
      isVideo: widget.callType == 'video',
      palette: CallPalette.caller(
          brightness: MediaQuery.platformBrightnessOf(context),
          widget.callerTheme,
          branding: widget.branding),
      branding: widget.branding,
      imageUrl: widget.receiverImage,
      isAudioOn: _isAudioOn,
      isSpeakerOn: _isSpeakerOn,
      onToggleMic: () => setState(() => _isAudioOn = !_isAudioOn),
      onToggleSpeaker: () => setState(() => _isSpeakerOn = !_isSpeakerOn),
      onCancel: _cancelCall,
    );
    if (kIsWeb) {
      return Dialog(
        backgroundColor: Colors.transparent,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: SizedBox(
            width: MediaQuery.sizeOf(context).width * 0.35,
            height: 580,
            child: view,
          ),
        ),
      );
    }
    // Back button / swipe-back must cancel the call too, otherwise the other
    // phone keeps ringing because the server never hears about it.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancelCall();
      },
      child: Scaffold(body: view),
    );
  }

  @override
  void dispose() {
    callTimeoutTimer?.cancel();
    // Only this screen's own listener: `offMessage('callEnded')` alone would
    // also drop the call screen's that opens right after Accept.
    if (_onCallEnded != null) {
      Callora.socketService.offMessage('callEnded', _onCallEnded);
    }
    Callora.socketService.offMessage('callRejected');
    Callora.socketService.offMessage('callAccepted');
    Callora.socketService.offMessage('callMissed');
    Callora.socketService.offMessage('getRoomId');
    unawaited(audioManager.dispose());
    super.dispose();
  }
}
