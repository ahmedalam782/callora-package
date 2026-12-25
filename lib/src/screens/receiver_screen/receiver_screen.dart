import '../../mixins/mixins.dart';
import '../../services/services.dart';
import '../../utils/utils.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../voice_activity.dart';
import 'package:callora/src/screens/receiver_screen/widgets/build_receiver_audio_call_widget.dart';
import 'package:callora/src/screens/receiver_screen/widgets/build_receiver_end_call_widget.dart';
import 'package:callora/src/screens/receiver_screen/widgets/build_receiver_video_call_widget.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../callora.dart';
import '../../active_call.dart';
import '../../handle_incoming_call_notification.dart';
import '../../native_call/early_answer.dart';
import '../../utils/close_own_route.dart';

class ReceiverScreen extends StatefulWidget {
  final String callerId, receiverId, callId, callerName, callType;
  final bool haveMic, haveSpeaker, haveCamera;
  final ReceiverTheme? receiverTheme;
  final CallBranding? branding;
  final String? callerImage;

  const ReceiverScreen({
    super.key,
    required this.callerId,
    required this.receiverId,
    required this.callId,
    required this.callerName,
    required this.callType,
    this.haveMic = true,
    this.haveSpeaker = false,
    this.haveCamera = true,
    required this.receiverTheme,
    this.branding,
    this.callerImage,
  });

  @override
  State<ReceiverScreen> createState() => _ReceiverScreenState();
}

class _ReceiverScreenState extends State<ReceiverScreen>
    with
        CallTeardown<ReceiverScreen>,
        LocalMediaState<ReceiverScreen>,
        CallDurationTimer<ReceiverScreen>,
        PeerAwayIndicator<ReceiverScreen> {
  @override
  ({String callerId, String receiverId, String callId}) get callIds => (
        callerId: widget.callerId,
        receiverId: widget.receiverId,
        callId: widget.callId,
      );

  @override
  PeerSession get session => _session;

  @override
  SocketListenerGroup get listeners => _listeners;

  /// Stops the call time and the wait for the offer.
  @override
  void stopAllTimers() {
    _offerTimeout?.cancel();
    stopDurationTimer();
  }

  // The WebRTC part of the call (connection, media, renderers, answer / ICE).
  late PeerSession _session = PeerSession(
    callId: widget.callId,
    video: widget.callType == 'video' && widget.haveCamera,
    audio: widget.callType == 'voice' || widget.haveMic,
    videoUpgrade:
        widget.callType == CallType.audioVideo.wire && widget.haveCamera,
    isActive: () => mounted && !isDisposingCall,
  );
  RTCPeerConnection? get _peerConnection => _session.connection;
  final VoiceActivity _voice = VoiceActivity();

  RTCVideoRenderer? get _localRenderer => _session.localRenderer;
  RTCVideoRenderer? get _remoteRenderer => _session.remoteRenderer;

  // Call State
  bool isRemoteVideoOn = false;

  // Pending Operations (for race condition handling)
  final PendingSignals _signals = PendingSignals();

  // Timer
  Timer? _offerTimeout;
  bool _offerReceived = false;

  // Socket listeners cleanup
  final SocketListenerGroup _listeners = SocketListenerGroup();

  /// The time counts from when the two phones connect, not from the answer.
  @override
  void trackPeerConnected(RTCIceConnectionState state) {
    super.trackPeerConnected(state);
    if (peerConnected && !isCallEnded) startDurationTimer();
  }

  @override
  void initState() {
    super.initState();
    // A video call starts on the loudspeaker (the phone is held away).
    isSpeakerOn =
        widget.haveSpeaker || (widget.callType == 'video' && widget.haveCamera);
    // A voice call starts with both cameras off.
    if (_session.videoUpgrade) {
      isVideoOn = false;
      remoteCameraOn = false;
    }
    ActiveCall.register(widget.callId, leaveCall);
    _voice.start(() => _peerConnection);
    _initializeCall();
  }

  bool get _isClosed => !mounted || isDisposingCall;

  /// Waits (up to 10 s) until the call socket is connected.
  Future<void> _waitForSocket() async {
    final connected = Callora.socketService.connected;
    if (connected.value) return;
    final completer = Completer<void>();
    void listener() {
      if (connected.value && !completer.isCompleted) completer.complete();
    }

    connected.addListener(listener);
    try {
      await completer.future.timeout(const Duration(seconds: 10));
    } on TimeoutException {
      debugPrint('[calling] socket not connected after 10 s; accepting anyway');
    } finally {
      connected.removeListener(listener);
    }
  }

  /// تهيئة المكالمة بشكل متتالي لتجنب Race Conditions
  Future<void> _initializeCall() async {
    try {
      // 1. تمكين Wakelock أولاً
      await WakelockPlus.enable();

      // Taken in the same step as the listeners start, so nothing is lost
      // or handled twice.
      final early = EarlyAnswer.wasSent(widget.callId)
          ? EarlyAnswer.take(widget.callId)
          : null;
      // A voice call may already be talking: its audio connection was opened
      // while the app was in the background. Use it instead of a new one.
      final adopted =
          early == null ? null : EarlyAnswer.takeSession(widget.callId);
      if (adopted != null) {
        adopted.isActive = () => mounted && !isDisposingCall;
        _session = adopted;
        // Answered in the background: the offer will not come again.
        _offerReceived = adopted.hasOffer;
      }

      // 2. تهيئة Socket listeners
      _setupSocketListeners();

      // Ended while this screen was opening (the other side could not use the
      // microphone, or hung up at once): that `callEnded` came before these
      // listeners and will not come again.
      if (wasIncomingSeen('ended', widget.callId)) {
        _handleCallEnded({'callId': widget.callId});
        return;
      }

      // Opened straight from a notification (cold start or background), the
      // socket may still be connecting. Messages sent now would be buffered and
      // reach the server before this user has joined it, so the accept would be
      // ignored and the call would never connect. Wait for the connection.
      await _waitForSocket();
      // Closed while waiting: nothing to accept or to open any more.
      if (_isClosed) return;

      // Answered on the phone's own call screen: that already joined the room
      // and sent `accept-call` (a second one would end the call), and kept
      // the caller's offer, which is replayed to the listeners above.
      if (early != null) {
        // The caller already hung up while the app was in the background:
        // close now, before the microphone and the connection are opened.
        for (final (event, data) in early) {
          if (event == 'callEnded' && isEventForCall(data, widget.callId)) {
            _handleCallEnded(data);
            return;
          }
        }
        for (final (event, data) in early) {
          if (event == 'offer') {
            _handleOffer(data);
          } else if (event == 'callEnded') {
            _handleCallEnded(data);
          } else {
            _handleIceCandidate(data);
          }
        }
      } else {
        // 3. الانضمام لغرفة المكالمة
        CallSignals.joinRoom(widget.callId);

        // 4. قبول المكالمة
        CallSignals.acceptCall(widget.callId);
      }

      // Accepted a call that is already over (caller cancelled, server never
      // said so): no offer ever comes, so close instead of hanging.
      _offerTimeout = Timer(const Duration(seconds: 30), () {
        if (mounted && !_offerReceived && !isCallEnded) {
          debugPrint('[calling] no offer after 30 s: closing');
          leaveCall();
        }
      });

      // 5. تهيئة Renderers (إذا كانت مكالمة فيديو)
      if (_session.video || _session.videoUpgrade) {
        await _initializeRenderers();
        // Video that arrived before there was anywhere to show it.
        final remote = _session.remoteVideoStream;
        if (remote != null && mounted) {
          setState(() {
            _remoteRenderer?.srcObject = remote;
            isRemoteVideoOn = true;
          });
        }
      }
      if (_isClosed) {
        await _session.close();
        return;
      }

      // 6. تهيئة PeerConnection والحصول على Media Stream
      await _initializeWebRTC();
      // Closed while the camera and microphone were opening: release them.
      if (_isClosed) {
        await _session.close();
        return;
      }

      // 7. معالجة العمليات المؤجلة
      await _signals.markReady({
        'offer': _processOffer,
        'ice': _processIceCandidate,
      });
      debugPrint('Call initialization completed successfully');
    } catch (e) {
      debugPrint('Failed to initialize call: $e');
      unawaited(Callora.reportMediaError(e));
      _handleInitializationError();
    }
  }

  /// إعداد Socket listeners مع تتبع الأسماء للتنظيف لاحقاً
  void _setupSocketListeners() {
    // Offer listener
    _listeners.on('offer', _handleOffer);

    // ICE Candidate listener
    _listeners.on('iceCandidate', _handleIceCandidate);

    // Call Ended listener
    _listeners.on('callEnded', _handleCallEnded);

    _listeners.on('userDisconnected', handleUserDisconnected);

    debugPrint('Socket listeners setup completed');
  }

  /// تهيئة Video Renderers
  Future<void> _initializeRenderers() => _session.initRenderers();

  /// تهيئة WebRTC Connection
  Future<void> _initializeWebRTC() async {
    try {
      final pc = _session.connection;
      if (pc != null) {
        // Opened in the background (see EarlyAnswer): only listen to it now.
        pc.onIceConnectionState = trackPeerConnected;
        final state = pc.iceConnectionState;
        if (state != null) trackPeerConnected(state);
        applyCameraAvailability();
        return;
      }
      await _session.openConnection(
        onTrack: _handleRemoteTrack,
        onIceState: trackPeerConnected,
        onRemoteCamera: handleRemoteCamera,
      );
      await _session.openMedia(
        audioOn: isAudioOn,
        speakerOn: isSpeakerOn,
        onLocalVideo: () {
          if (mounted) setState(() {});
        },
      );
      applyCameraAvailability();
      debugPrint('WebRTC initialization completed');
    } catch (e) {
      debugPrint('Error initializing WebRTC: $e');
      throw Exception('Failed to initialize WebRTC: $e');
    }
  }

  /// معالجة Remote Track
  void _handleRemoteTrack(RTCTrackEvent event) {
    if (event.track.kind == 'video' && event.streams.isNotEmpty) {
      setState(() {
        _remoteRenderer?.srcObject = event.streams[0];
        isRemoteVideoOn = true;
      });
      debugPrint('Remote video track received');

      // معالجة انتهاء Track
      event.track.onEnded = () {
        if (mounted && !isDisposingCall) {
          setState(() {
            isRemoteVideoOn = false;
          });
          debugPrint('Remote video track ended');
        }
      };
    }
  }

  /// معالجة Offer
  void _handleOffer(dynamic data) async {
    if (!mounted || isDisposingCall) return;

    debugPrint('Offer received: $data');
    _offerReceived = true;
    _offerTimeout?.cancel();

    await _signals.handleOrQueue('offer', data, _processOffer);
  }

  /// معالجة Offer فعلياً
  Future<void> _processOffer(Map<String, dynamic> data) async {
    try {
      await _session.answerOffer(data);
      debugPrint('Offer processed and answer sent');
    } catch (e) {
      debugPrint('Error processing offer: $e');
      Callora.reportError('Failed to process call offer: $e');
    }
  }

  /// معالجة ICE Candidate
  void _handleIceCandidate(dynamic data) async {
    if (!mounted || isDisposingCall) return;

    debugPrint('ICE candidate received: $data');

    await _signals.handleOrQueue('ice', data, _processIceCandidate);
  }

  /// معالجة ICE Candidate فعلياً
  Future<void> _processIceCandidate(Map<String, dynamic> data) async {
    try {
      await _session.addIceCandidate(data);
      debugPrint('ICE candidate added');
    } catch (e) {
      debugPrint('Error adding ICE candidate: $e');
    }
  }

  /// معالجة انتهاء المكالمة
  void _handleCallEnded(dynamic data) {
    debugPrint('Call ended event received: $data');
    // An end event of another call (for example the previous one, which a new
    // call replaced) must not close this call.
    if (!isEventForCall(data, widget.callId)) {
      debugPrint('[calling] callEnded ignored: it is for another call');
      return;
    }
    final reason = data is Map ? '${data['reason'] ?? ''}' : '';
    // The call was already over when we answered (`not_ringing`), or it ended
    // before it connected: there is nothing to show, so close straight away
    // instead of an empty "Call ended 00:00" screen. Nothing is sent back.
    if (mounted &&
        !isCallEnded &&
        !isDisposingCall &&
        !_offerReceived &&
        CallEndReason.parse(reason).isDeadBeforeConnect) {
      debugPrint('[calling] call was already over ($reason): closing');
      isCallEnded = true;
      isDisposingCall = true;
      stopAllTimers();
      unawaited(cleanupCall());
      closeOwnRoute(context);
      return;
    }
    if (mounted && !isCallEnded && !isDisposingCall) {
      setState(() {
        isCallEnded = true;
      });
      stopAllTimers();
      unawaited(cleanupCall());
    }
  }

  /// معالجة خطأ التهيئة
  void _handleInitializationError() {
    if (mounted) {
      leaveCallImmediately();
    }
  }

  void _redial() {
    if (!mounted) return;
    closeOwnRoute(context);
    Callora.startCall(
      // On ReceiverScreen, widget.receiverId is the local user and
      // widget.callerId is the remote party we want to call back.
      callerId: widget.receiverId,
      receiverId: widget.callerId,
      callType: CallType.fromWire(widget.callType),
      receiverName: widget.callerName,
      receiverImage: widget.callerImage,
      branding: widget.branding,
    );
  }

  /// A video call, or a voice call in which the camera can be turned on: it
  /// looks the same before and after.
  bool get _showsVideo =>
      (widget.callType == 'video' && widget.haveCamera) ||
      _session.videoUpgrade;

  @override
  Widget build(BuildContext context) {
    debugPrint('Building UI for callType: ${widget.callType}');

    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: isCallEnded
                ? ReceiverEndedCallUI(
                    callerName: widget.callerName,
                    duration: formatCallDuration(callDuration),
                    receiverTheme: widget.receiverTheme,
                    branding: widget.branding,
                    imageUrl: widget.callerImage,
                    onCallAgain: _redial,
                  )
                : (_showsVideo
                    ? ReceiverVideoCallUI(
                        remoteRenderer: _remoteRenderer,
                        localRenderer: _localRenderer,
                        callerName: widget.callerName,
                        duration: formatCallDuration(callDuration),
                        onEndCall: leaveCall,
                        onToggleMic: toggleMic,
                        onSwitchCamera: switchCamera,
                        onToggleCamera: toggleCamera,
                        onToggleSpeaker: toggleSpeaker,
                        isAudioOn: isAudioOn,
                        isVideoOn: isVideoOn,
                        isFrontCameraSelected: isFrontCameraSelected,
                        isSpeakerOn: isSpeakerOn,
                        // With both cameras off in a voice call there is no
                        // "camera is off" to explain.
                        isRemoteVideoOn: isRemoteVideoOn &&
                            (!_session.videoUpgrade ||
                                remoteCameraOn ||
                                isVideoOn),
                        voiceCall: _session.videoUpgrade,
                        reconnecting: peerAway,
                        isRemoteCameraOn: remoteCameraOn,
                        isConnected: hasConnected,
                        receiverTheme: widget.receiverTheme,
                        imageUrl: widget.callerImage,
                      )
                    : ReceiverAudioCallUI(
                        callerName: widget.callerName,
                        duration: formatCallDuration(callDuration),
                        onEndCall: leaveCall,
                        onToggleMic: toggleMic,
                        onToggleSpeaker: toggleSpeaker,
                        isAudioOn: isAudioOn,
                        isSpeakerOn: isSpeakerOn,
                        receiverTheme: widget.receiverTheme,
                        branding: widget.branding,
                        imageUrl: widget.callerImage,
                        voice: _voice.state,
                        connecting: !hasConnected,
                        reconnecting: peerAway,
                      )),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    debugPrint('Disposing ReceiverScreen');
    if (!isDisposingCall) {
      isDisposingCall = true;
      cleanupCall();
    }
    ActiveCall.unregister(widget.callId, leaveCall);
    disposePeerAway();
    _voice.dispose();
    super.dispose();
  }
}
