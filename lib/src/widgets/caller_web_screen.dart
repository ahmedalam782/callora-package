import '../services/web_media.dart';
import '../mixins/call_duration_timer.dart';
import '../services/call_media_controls.dart';
import '../services/socket_listener_group.dart';
import '../services/call_signals.dart';
import 'caller_web/web_call_controls.dart';
import 'caller_web/web_info_chip.dart';
import 'caller_web/web_local_preview.dart';
import 'caller_web/web_remote_video.dart';
import '../utils/call_format.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../callora.dart';

class CallerWebScreen extends StatefulWidget {
  final String callerId, receiverId, callId, receiverName;

  const CallerWebScreen({
    super.key,
    required this.callerId,
    required this.receiverId,
    required this.callId,
    required this.receiverName,
  });

  @override
  State<CallerWebScreen> createState() => _CallerWebScreenState();
}

class _CallerWebScreenState extends State<CallerWebScreen>
    with CallDurationTimer<CallerWebScreen> {
  @override
  bool get isDisposingCall => false;

  final SocketListenerGroup _listeners = SocketListenerGroup();

  late RTCPeerConnection _peerConnection;
  late RTCVideoRenderer _localRenderer;
  late RTCVideoRenderer _remoteRenderer;
  bool isAudioOn = true,
      isVideoOn = true,
      isFrontCameraSelected = true,
      isRemoteVideoOn = true,
      isSpeakerOn = false;

  // متغير لتتبع ما إذا كان هناك فيديو محلي متاح
  bool localStreamHasVideo = false;

  // علم لتتبع تعيين الوصف البعيد
  bool _isRemoteDescriptionSet = false;

  // دالة لتنسيق مدة المكالمة إلى دقائق وثواني
  bool isCallEnded = false;

  @override
  void initState() {
    CallSignals.joinRoom(widget.callId);
    _handleSocket();
    // _initializeRenderers();
    // _initializeCallListeners();
    // _initializeCall();

    _listeners.on('callEnded', (data) {
      stopDurationTimer();

      if (mounted) {
        setState(() {
          isCallEnded = true;
        });
      }

      if (mounted) {
        Navigator.pop(context);
      }

      // Navigator.pop(Callora.navigatorKey!.currentContext!);

      // stopDurationTimer();
    });
    if (mounted) {
      startDurationTimer();
    }

    super.initState();
  }

  // تهيئة الـ Renderers
  Future<void> _initializeRenderers() async {
    _localRenderer = RTCVideoRenderer();
    _remoteRenderer = RTCVideoRenderer();
    await _localRenderer.initialize();
    await _remoteRenderer.initialize();
  }

  // دالة للتعامل مع الاتصال بخادم الإشارة
  void _handleSocket() async {
    CallSignals.joinRoom(widget.callId);
    await _initializeRenderers();
    await _initializeCall();
    _initializeCallListeners();
  }

  // تهيئة الاتصال
  Future<void> _initializeCall() async {
    _peerConnection = await createPeerConnection({
      'iceServers': await Callora.resolveIceServers(),
    });

    _peerConnection.onIceCandidate = (RTCIceCandidate? candidate) {
      if (candidate != null) {
        debugPrint("candidate in onIceCandidate: ${candidate.toMap()}");
        Callora.socketService.emitMessage('ice-candidate', {
          'callId': widget.callId,
          'candidate': candidate.toMap(),
        });
      }
    };

    _peerConnection.onTrack = (RTCTrackEvent event) {
      debugPrint("Received track with kind: ${event.track.kind}");
      if (event.track.kind == 'video') {
        debugPrint("Received video track with id: ${event.track.id}");
        if (!mounted) return;
        setState(() {
          _remoteRenderer.srcObject = event.streams[0];
          isRemoteVideoOn = true;
        });
        event.track.onEnded = () {
          if (!mounted) return;
          setState(() {
            isRemoteVideoOn = false;
          });
        };
        debugPrint("isRemoteVideoOn : $isRemoteVideoOn");
        debugPrint(
            "Remote stream set to renderer: ${_remoteRenderer.srcObject}");
      } else if (event.track.kind == 'audio') {
        debugPrint("Received audio track with id: ${event.track.id}");
        // يمكنك التعامل مع الصوت إذا لزم الأمر، ولكن RTCVideoRenderer يتعامل مع الصوت تلقائيًا
      }
    };

    try {
      MediaStream? localStream = await WebMedia.openLocalStream(
        onError: () {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  'لا يمكن الوصول إلى الكاميرا أو الميكروفون. يرجى التحقق من الأذونات والأجهزة.'),
            ),
          );
        },
      );
      if (localStream != null) {
        localStream.getTracks().forEach((track) {
          _peerConnection.addTrack(track, localStream);
        });
        setState(() {
          _localRenderer.srcObject = localStream;
          localStreamHasVideo = localStream.getVideoTracks().isNotEmpty;
          isVideoOn =
              localStreamHasVideo; // تعيين حالة الفيديو بناءً على وجود مسار فيديو
        });
      } else {
        debugPrint("Failed to get user media.");
        // يمكنك إظهار رسالة للمستخدم أو العودة إلى الشاشة السابقة
      }

      var offer = await _peerConnection.createOffer({
        'offerToReceiveVideo': 1,
        'offerToReceiveAudio': 1,
      });
      await _peerConnection.setLocalDescription(offer);

      debugPrint("callID in caller : ${widget.callId}");

      Callora.socketService.emitMessage('make-offer', {
        'callId': widget.callId,
        'offer': offer.toMap(),
      });
    } catch (e) {
      debugPrint("Unable to initialize call: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('حدث خطأ أثناء بدء المكالمة.'),
          ),
        );
      }
    }
  }

  // إعداد مستمعي المكالمات
  void _initializeCallListeners() {
    _listeners.on('answer', (data) async {
      if (!_isRemoteDescriptionSet) {
        debugPrint("answer socket : $data");
        var answer = RTCSessionDescription(
            data['answer']['sdp'], data['answer']['type']);
        try {
          await _peerConnection.setRemoteDescription(answer);
          _isRemoteDescriptionSet = true;
        } catch (e) {
          debugPrint("Error setting remote description: $e");
        }
      } else {
        debugPrint(
            "Remote description already set. Ignoring duplicate answer.");
      }
    });

    _listeners.on('iceCandidate', (data) async {
      debugPrint("iceCandidate socket : $data");
      var candidate = RTCIceCandidate(
        data['candidate']['candidate'],
        data['candidate']['sdpMid'],
        data['candidate']['sdpMLineIndex'],
      );
      try {
        await _peerConnection.addCandidate(candidate);
      } catch (e) {
        debugPrint("Error adding ICE candidate: $e");
      }
    });
  }

  // دالة لإنهاء المكالمة
  void _leaveCall() async {
    if (mounted) {
      stopDurationTimer();
    }
    // CallHandler.endCall(widget.callId);
    // CallingKitService.endCall(widget.callId);
    Callora.callStatusController.add(CallStatus.ended);
    // await _peerConnection.close();
    // _cleanupRenderers();

    CallSignals.endCall(
        receiverId: widget.receiverId,
        callerId: widget.callerId,
        callId: widget.callId);

    Future.delayed(const Duration(seconds: 1), () {
      if (!isCallEnded) {
        Navigator.pop(Callora.navigatorKey!.currentContext!);
      }
    });

    // if (mounted) {
    //   Navigator.of(context).pop();
    // }
  }

  // دالة لتبديل حالة الميكروفون
  void _toggleMic() {
    isAudioOn = !isAudioOn;
    final stream = _localRenderer.srcObject;
    if (stream != null) CallMediaControls.setAudioEnabled(stream, isAudioOn);
    setState(() {});
  }

  // دالة لتبديل حالة الكاميرا
  void _toggleCamera() {
    isVideoOn = !isVideoOn;
    final stream = _localRenderer.srcObject;
    if (stream != null) CallMediaControls.setVideoEnabled(stream, isVideoOn);
    setState(() {});
  }

  // دالة لتبديل الكاميرا (الكاميرا الأمامية والخلفية)
  void _switchCamera() {
    if (!localStreamHasVideo) {
      debugPrint("Switch camera not supported as there is no local camera.");
      return;
    }
    isFrontCameraSelected = !isFrontCameraSelected;
    final stream = _localRenderer.srcObject;
    if (stream != null) CallMediaControls.switchCamera(stream);
    setState(() {});
  }

  // دالة لتبديل السماعات (غير مدعومة بشكل مباشر على الويب)
  // ignore: unused_element
  void _toggleSpeaker() {
    isSpeakerOn = !isSpeakerOn;

    if (isSpeakerOn) {
      // لا توجد طريقة مباشرة لتمكين السماعات على الويب
      // يمكنك استخدام JavaScript interop إذا لزم الأمر
    } else {
      // لا توجد طريقة مباشرة لإيقاف السماعات على الويب
    }

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            WebRemoteVideo(renderer: _remoteRenderer),
            Positioned(
              top: 20,
              left: 10,
              child: WebInfoChip(
                text: formatCallDuration(callDuration),
                icon: Icons.network_check_rounded,
                iconColor: Colors.blue,
              ),
            ),
            Positioned(
              top: 20,
              right: 10,
              child: WebInfoChip(
                text: widget.receiverName,
                icon: Icons.person_rounded,
                iconColor: Colors.blueGrey,
              ),
            ),
            Positioned(
              right: 20,
              bottom: 120,
              child: WebLocalPreview(
                renderer: _localRenderer,
                hasVideo: localStreamHasVideo,
                mirror: !isFrontCameraSelected,
              ),
            ),
            Positioned(
              bottom: 30,
              left: 0,
              right: 0,
              child: WebCallControls(
                isAudioOn: isAudioOn,
                isVideoOn: isVideoOn,
                isFrontCameraSelected: isFrontCameraSelected,
                hasLocalVideo: localStreamHasVideo,
                onEnd: _leaveCall,
                onToggleMic: _toggleMic,
                onSwitchCamera: _switchCamera,
                onToggleCamera: _toggleCamera,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    // debugPrint("I am in dispose for caller");
    stopDurationTimer();
    _localRenderer.srcObject?.getTracks().forEach((track) => track.stop());
    CallMediaControls.disposeRenderer(_localRenderer, 'Local');
    CallMediaControls.disposeRenderer(_remoteRenderer, 'Remote');
    _peerConnection.onTrack = null;
    _peerConnection.onIceCandidate = null;
    _peerConnection.close();
    _listeners.clear();

    // CallingKitService.endCall(widget.callId);

    super.dispose();
  }
}
