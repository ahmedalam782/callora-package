import '../../mixins/mixins.dart';
import '../../services/services.dart';
import '../../utils/utils.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../voice_activity.dart';
import 'package:callora/src/screens/caller_screen/widgets/build_caller_audio_call_widget.dart';
import 'package:callora/src/screens/caller_screen/widgets/build_caller_end_call_widget.dart';
import 'package:callora/src/screens/caller_screen/widgets/build_caller_video_call_widget.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../callora.dart';
import '../../active_call.dart';
import '../../handle_incoming_call_notification.dart';
import '../../utils/close_own_route.dart';

class CallerScreen extends StatefulWidget {
  final String callerId, receiverId, callId, receiverName, callType;
  final bool haveMic, haveSpeaker, haveCamera;
  final bool initialAudioOn;
  final CallerTheme? callerTheme;
  final CallBranding? branding;
  final String? receiverImage;

  const CallerScreen({
    super.key,
    required this.callerId,
    required this.receiverId,
    required this.callId,
    required this.callType,
    required this.receiverName,
    this.haveMic = true,
    this.initialAudioOn = true,
    this.haveSpeaker = false,
    this.haveCamera = true,
    this.callerTheme,
    this.branding,
    this.receiverImage,
  });

  @override
  State<CallerScreen> createState() => _CallerScreenState();
}

class _CallerScreenState extends State<CallerScreen>
    with
        CallTeardown<CallerScreen>,
        LocalMediaState<CallerScreen>,
        CallDurationTimer<CallerScreen>,
        PeerAwayIndicator<CallerScreen>,
        ConnectionRetry<CallerScreen> {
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

  @override
  bool get reportEndedOnImmediateLeave => true;

  @override
  Future<void> resendOffer() => _session.createAndSendOffer(iceRestart: true);

  // The WebRTC part of the call (connection, media, renderers, offer / ICE).
  late final PeerSession _session = PeerSession(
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
  @override
  bool isRemoteVideoOn = false;

  // Connection State

  // Pending Operations
  final PendingSignals _signals = PendingSignals();

  // Timers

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
    isAudioOn = widget.initialAudioOn;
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
    debugPrint('Init State');
    _initializeCall();
  }

  /// تهيئة المكالمة بشكل متتالي
  Future<void> _initializeCall() async {
    try {
      // 1. تمكين Wakelock
      await WakelockPlus.enable();

      // 2. إعداد Socket listeners
      _setupSocketListeners();

      // Ended while this screen was opening (the other side could not use the
      // microphone, or hung up at once): that `callEnded` came before these
      // listeners and will not come again.
      if (wasIncomingSeen('ended', widget.callId)) {
        _handleCallEnded({'callId': widget.callId});
        return;
      }

      // 3. الانضمام لغرفة المكالمة
      // CallSignals.joinRoom(widget.callId);
      //TODO: Uncomment this line when the joinCallRoom event is implemented

      // 4. تهيئة Video Renderers (إذا كانت مكالمة فيديو)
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
      // Closed while getting ready: release what was opened and stop.
      if (!mounted || isDisposingCall) {
        await _session.close();
        return;
      }

      // 5. تهيئة WebRTC
      await _initializeWebRTC();
      if (!mounted || isDisposingCall) {
        await _session.close();
        return;
      }

      // 6. إنشاء وإرسال Offer
      await _createAndSendOffer();

      // 7. بدء مؤقت انتظار الاتصال
      startConnectionTimeout();

      // 8. معالجة الرسائل المؤجلة
      await _signals.markReady({
        'answer': _processAnswer,
        'ice': _processIceCandidate,
      });
      debugPrint('Caller initialization completed successfully');
    } catch (e) {
      debugPrint('Failed to initialize caller: $e');
      _handleInitializationError(e.toString());
    }
  }

  /// إعداد Socket listeners
  void _setupSocketListeners() {
    // Answer listener
    _listeners.on('answer', _handleAnswer);

    // ICE Candidate listener
    _listeners.on('iceCandidate', _handleIceCandidate);

    // Call Ended listener
    _listeners.on('callEnded', _handleCallEnded);

    _listeners.on('userDisconnected', handleUserDisconnected);

    // Acknowledgment listeners
    _listeners.on('offerAck', _handleOfferAck);

    _listeners.on('answerAck', _handleAnswerAck);

    debugPrint('Socket listeners setup completed');
  }

  /// تهيئة Video Renderers
  Future<void> _initializeRenderers() => _session.initRenderers();

  /// تهيئة WebRTC
  Future<void> _initializeWebRTC() async {
    try {
      await _session.openConnection(
        onIceState: (state) {
          handleIceConnectionState(state);
          trackPeerConnected(state);
        },
        onPeerState: handlePeerConnectionState,
        onTrack: _handleRemoteTrack,
        createStateChannel: true,
        onRemoteCamera: handleRemoteCamera,
      );
      await _session.openMedia(
        audioOn: isAudioOn,
        speakerOn: isSpeakerOn,
        strict: true,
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

  /// إنشاء وإرسال Offer
  Future<void> _createAndSendOffer() => _session.createAndSendOffer();

  /// معالجة Remote Track
  void _handleRemoteTrack(RTCTrackEvent event) {
    if (event.track.kind == 'video' && event.streams.isNotEmpty) {
      debugPrint('Remote video track received: ${event.track.id}');

      if (_remoteRenderer == null) {
        debugPrint('Error: Remote renderer not initialized');
        setConnectionError('Remote renderer not initialized');
        return;
      }

      setState(() {
        _remoteRenderer!.srcObject = event.streams[0];
        isRemoteVideoOn = true;
        connectionFailed = false;
        errorMessage = null;
        retryCount = 0;
      });

      stopConnectionTimeout();

      // معالجة انتهاء Track
      event.track.onEnded = () {
        if (mounted && !isCallEnded && !isDisposingCall) {
          debugPrint('Remote video track ended');
          setConnectionError('Video stream stopped');
        }
      };
    }
  }

  /// معالجة Answer
  void _handleAnswer(dynamic data) async {
    if (!mounted || isDisposingCall) return;

    debugPrint(
        'Answer received: ${data['answer']['sdp'].substring(0, 100)}...');

    // إرسال Acknowledgment
    Callora.socketService.emitMessage('answerAck', {'callId': widget.callId});

    await _signals.handleOrQueue('answer', data, _processAnswer);
  }

  /// معالجة Answer فعلياً
  Future<void> _processAnswer(Map<String, dynamic> data) async {
    try {
      await _session.applyAnswer(data);
      debugPrint('Answer processed successfully');
    } catch (e) {
      debugPrint('Error processing answer: $e');
      setConnectionError('Failed to process answer');
    }
  }

  /// معالجة ICE Candidate
  void _handleIceCandidate(dynamic data) async {
    if (!mounted || isDisposingCall) return;

    debugPrint('ICE candidate received: ${data['candidate']['candidate']}');

    await _signals.handleOrQueue('ice', data, _processIceCandidate);
  }

  /// معالجة ICE Candidate فعلياً
  Future<void> _processIceCandidate(Map<String, dynamic> data) async {
    try {
      await _session.addIceCandidate(data);
      debugPrint('ICE candidate added successfully');
    } catch (e) {
      debugPrint('Error adding ICE candidate: $e');
      setConnectionError('Failed to add ICE candidate');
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
    if (mounted && !isCallEnded && !isDisposingCall) {
      _endCall();
    }
  }

  /// معالجة Offer Acknowledgment
  void _handleOfferAck(dynamic data) {
    debugPrint('Offer acknowledgment received: $data');
  }

  /// معالجة Answer Acknowledgment
  void _handleAnswerAck(dynamic data) {
    debugPrint('Answer acknowledgment received: $data');
  }

  /// معالجة خطأ التهيئة
  void _handleInitializationError(String error) {
    setConnectionError('Initialization failed: $error');
    leaveCallImmediately();
  }

  /// إنهاء المكالمة
  void _endCall() {
    if (isCallEnded || isDisposingCall) return;

    isCallEnded = true;
    stopAllTimers();

    setState(() {});
    unawaited(cleanupCall());
    debugPrint('Call ended');
  }

  void _redial() {
    if (!mounted) return;
    closeOwnRoute(context);
    Callora.startCall(
      callerId: widget.callerId,
      receiverId: widget.receiverId,
      callType: CallType.fromWire(widget.callType),
      receiverName: widget.receiverName,
      receiverImage: widget.receiverImage,
      branding: widget.branding,
    );
  }

  /// إيقاف كل Timers
  @override
  void stopAllTimers() {
    stopDurationTimer();
    stopConnectionTimeout();
    stopRetryTimer();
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
                ? CallerEndedCallUI(
                    receiverName: widget.receiverName,
                    duration: formatCallDuration(callDuration),
                    callerTheme: widget.callerTheme,
                    branding: widget.branding,
                    imageUrl: widget.receiverImage,
                    onCallAgain: _redial,
                  )
                : (_showsVideo
                    ? CallerVideoCallUI(
                        remoteRenderer: _remoteRenderer,
                        localRenderer: _localRenderer,
                        receiverName: widget.receiverName,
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
                        isRemoteCameraOn: remoteCameraOn,
                        isConnected: hasConnected,
                        reconnecting: peerAway || reconnecting,
                        connectionFailed: connectionFailed,
                        errorMessage: errorMessage,
                        onRetry: retryFromUI,
                        callerTheme: widget.callerTheme,
                        imageUrl: widget.receiverImage,
                      )
                    : CallerAudioCallUI(
                        receiverName: widget.receiverName,
                        duration: formatCallDuration(callDuration),
                        onEndCall: leaveCall,
                        onToggleMic: toggleMic,
                        onToggleSpeaker: toggleSpeaker,
                        isAudioOn: isAudioOn,
                        isSpeakerOn: isSpeakerOn,
                        callerTheme: widget.callerTheme,
                        branding: widget.branding,
                        imageUrl: widget.receiverImage,
                        voice: _voice.state,
                        connecting: !hasConnected,
                        reconnecting: peerAway || reconnecting,
                      )),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    debugPrint('Disposing CallerScreen');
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
