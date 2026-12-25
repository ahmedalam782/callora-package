import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../callora.dart';
import 'call_media_controls.dart';
import 'call_signals.dart';

/// The WebRTC side of one call: the peer connection, the microphone / camera
/// stream, the video renderers, the offer / answer and the ICE candidates.
///
/// The camera limit of every call: 640x360 at 15 frames a second. A call is
/// charged by the minute and relayed by Callora's server, so a camera left at
/// full quality would cost far more than the price covers. Every call that
/// does not give its own limit gets this one, on both sides.
const Map<String, Object> defaultVideoConstraints = {
  'mandatory': {'maxWidth': '640', 'maxHeight': '360', 'maxFrameRate': '15'},
};

/// The caller and the receiver screen both use it, so each screen keeps only
/// what is really its own: the buttons, the timers, the retry rules and who
/// sends the offer. The screen gives [isActive] so no event is handled after
/// the screen is closing.
class PeerSession {
  PeerSession({
    required this.callId,
    required this.video,
    required this.audio,
    required this.isActive,
    this.videoConstraints = defaultVideoConstraints,
    this.videoUpgrade = false,
  }) : _localCameraOn = !videoUpgrade;

  final String callId;

  /// A video call with a camera: renderers and a camera stream are needed.
  final bool video;

  /// A voice call in which the camera can be turned on later. The connection
  /// is made ready for video at the start, so no new offer is needed then.
  final bool videoUpgrade;

  /// The other side's video, kept for a screen that attaches after it arrived.
  MediaStream? remoteVideoStream;

  RTCRtpSender? _videoSender;
  MediaStream? _cameraStream;
  bool _isCaller = false;

  /// The microphone is used.
  final bool audio;

  /// `false` once the screen is closing: events are then ignored.
  bool Function() isActive;

  /// Camera settings (a size and frame-rate limit). [defaultVideoConstraints]
  /// when not given; pass `null` only to take the camera's own best quality.
  final Object? videoConstraints;

  RTCPeerConnection? connection;
  MediaStream? localStream;
  RTCVideoRenderer? localRenderer;
  RTCVideoRenderer? remoteRenderer;

  /// `false` when the camera could not be opened (no camera, or no
  /// permission): the call goes on with sound only, on the same video screen.
  bool cameraAvailable = true;

  RTCDataChannel? _stateChannel;
  void Function()? _removeConnectListener;
  bool _localCameraOn;

  /// Whether the caller's offer has reached this connection.
  bool hasOffer = false;
  void Function(bool on)? _onRemoteCamera;

  /// Creates and starts the two video renderers.
  Future<void> initRenderers() async {
    try {
      localRenderer = RTCVideoRenderer();
      remoteRenderer = RTCVideoRenderer();
      await Future.wait([
        localRenderer!.initialize(),
        remoteRenderer!.initialize(),
      ]);
      debugPrint('Video renderers initialized successfully');
    } catch (e) {
      debugPrint('Error initializing renderers: $e');
      throw Exception('Failed to initialize video renderers: $e');
    }
  }

  /// Creates the peer connection with the app's ICE servers, sends every local
  /// ICE candidate to the other side, and reports state changes and remote
  /// tracks through the callbacks.
  Future<void> openConnection({
    void Function(RTCIceConnectionState state)? onIceState,
    void Function(RTCPeerConnectionState state)? onPeerState,
    required void Function(RTCTrackEvent event) onTrack,

    /// The caller creates the small "state" data channel (set this to `true`
    /// before the offer is made); the receiver gets it from the connection.
    bool createStateChannel = false,

    /// The other side turned its camera on (`true`) or off (`false`).
    void Function(bool on)? onRemoteCamera,
  }) async {
    _onRemoteCamera = onRemoteCamera;
    _isCaller = createStateChannel;
    final pc = await createPeerConnection({
      'iceServers': await Callora.resolveIceServers(),
    });
    connection = pc;

    pc.onIceCandidate = (RTCIceCandidate? candidate) {
      if (candidate != null && isActive()) {
        debugPrint('Sending ICE Candidate: ${candidate.candidate}');
        Callora.socketService.emitMessage('ice-candidate', {
          'callId': callId,
          'candidate': candidate.toMap(),
        });
      }
    };
    if (onIceState != null) {
      pc.onIceConnectionState = (state) {
        debugPrint('ICE Connection State: $state');
        onIceState(state);
      };
    }
    if (onPeerState != null) {
      pc.onConnectionState = (state) {
        debugPrint('PeerConnection State: $state');
        onPeerState(state);
      };
    }
    pc.onTrack = (event) {
      if (event.track.kind == 'video' && event.streams.isNotEmpty) {
        remoteVideoStream = event.streams[0];
      }
      if (!isActive()) return;
      onTrack(event);
    };

    // After a network change the socket reconnects as a new socket: join the
    // call room again, or the offer and the ICE candidates never arrive.
    _removeConnectListener = Callora.socketService.addConnectListener(() {
      if (!isActive()) return;
      debugPrint('[calling] socket is back: joining the call room again');
      CallSignals.joinRoom(callId);
    });

    if (createStateChannel) {
      _bindStateChannel(
          await pc.createDataChannel('state', RTCDataChannelInit()));
    } else {
      pc.onDataChannel = _bindStateChannel;
    }
  }

  void _bindStateChannel(RTCDataChannel channel) {
    _stateChannel = channel;
    channel.onMessage = (RTCDataChannelMessage message) {
      if (message.isBinary || !isActive()) return;
      switch (message.text) {
        case 'camera:on':
          _onRemoteCamera?.call(true);
        case 'camera:off':
          _onRemoteCamera?.call(false);
      }
    };
    // Tell the other side the camera state as soon as the channel is open.
    channel.onDataChannelState = (state) {
      if (state == RTCDataChannelState.RTCDataChannelOpen) _sendCameraState();
    };
  }

  /// Tells the other side that your camera is on or off, so it can show your
  /// avatar instead of a black picture.
  void sendCameraState(bool on) {
    _localCameraOn = on;
    _sendCameraState();
  }

  void _sendCameraState() {
    final channel = _stateChannel;
    if (channel == null ||
        channel.state != RTCDataChannelState.RTCDataChannelOpen) {
      return;
    }
    channel.send(
      RTCDataChannelMessage(_localCameraOn ? 'camera:on' : 'camera:off'),
    );
  }

  /// Opens the microphone (and the camera for a video call) and adds the
  /// tracks to the connection. With [audioOn] / [speakerOn] the starting state
  /// of the microphone and the loudspeaker is applied. [strict] makes a missing
  /// stream or renderer an error. [onLocalVideo] runs once your own preview can
  /// be shown.
  Future<void> openMedia({
    bool? audioOn,
    bool speakerOn = false,
    bool strict = false,
    void Function()? onLocalVideo,
  }) async {
    try {
      final constraints = {
        'video': video ? (videoConstraints ?? true) : false,
        'audio': audio
            // Explicit voice processing: without echo cancellation the other
            // side hears their own voice back, a little late.
            ? {
                'echoCancellation': true,
                'noiseSuppression': true,
                'autoGainControl': true,
              }
            : false,
      };
      MediaStream stream;
      try {
        stream = await navigator.mediaDevices.getUserMedia(constraints);
      } catch (e) {
        if (!video) rethrow;
        // No camera or no permission: keep the call, without video.
        debugPrint('Camera unavailable, continuing with sound only: $e');
        cameraAvailable = false;
        _localCameraOn = false;
        stream = await navigator.mediaDevices
            .getUserMedia({...constraints, 'video': false});
      }
      localStream = stream;
      if (strict && stream.getTracks().isEmpty) {
        throw Exception('Failed to acquire local media stream');
      }

      for (final track in stream.getTracks()) {
        if (audioOn != null && track.kind == 'audio') {
          track.enabled = audioOn;
          if (speakerOn) {
            // ignore: deprecated_member_use
            track.enableSpeakerphone(true);
          }
        }
        await connection!.addTrack(track, stream);
        debugPrint('Track added: ${track.kind}');
      }
      // The caller offers a video line with nothing on it yet; the other side
      // answers it in [answerOffer].
      if (videoUpgrade && _isCaller) {
        final transceiver = await connection!.addTransceiver(
          kind: RTCRtpMediaType.RTCRtpMediaTypeVideo,
          init: RTCRtpTransceiverInit(
            direction: TransceiverDirection.SendRecv,
            streams: [stream],
          ),
        );
        _videoSender = transceiver.sender;
      }

      if (video && cameraAvailable && isActive()) {
        if (strict && localRenderer == null) {
          throw Exception('Local renderer not initialized');
        }
        localRenderer?.srcObject = stream;
        onLocalVideo?.call();
        debugPrint('Local video stream set');
      }
      debugPrint('Local stream acquired: ${stream.id}');
    } catch (e) {
      debugPrint('Error getting user media: $e');
      throw Exception('Failed to access camera/microphone: $e');
    }
  }

  /// Caller: creates the offer and sends it (`make-offer`). With [iceRestart]
  /// both sides look for a new network path, which is what brings a call back
  /// after the phone changed network (Wi-Fi to mobile data, or a lost signal).
  Future<void> createAndSendOffer({bool iceRestart = false}) async {
    try {
      var constraints = <String, dynamic>{};
      if (iceRestart) {
        try {
          await connection!.restartIce();
        } catch (e) {
          debugPrint('restartIce not available, using constraints: $e');
          constraints = {
            'mandatory': {'IceRestart': true},
            'optional': <dynamic>[],
          };
        }
      }
      final offer = await connection!.createOffer(constraints);
      if (offer.sdp == null) throw Exception('Failed to create offer');
      await connection!.setLocalDescription(offer);
      Callora.socketService.emitMessage('make-offer', {
        'callId': callId,
        'offer': offer.toMap(),
      });
      debugPrint('Offer created and sent');
    } catch (e) {
      debugPrint('Error creating offer: $e');
      throw Exception('Failed to create offer: $e');
    }
  }

  /// Caller: applies the answer of the other side.
  Future<void> applyAnswer(Map<String, dynamic> data) async {
    if (data['answer']?['sdp'] == null) {
      throw Exception('Invalid answer received');
    }
    await connection!.setRemoteDescription(
      RTCSessionDescription(data['answer']['sdp'], data['answer']['type']),
    );
  }

  /// Receiver: applies the offer, then creates and sends the answer
  /// (`make-answer`).
  Future<void> answerOffer(Map<String, dynamic> data) async {
    hasOffer = true;
    await connection!.setRemoteDescription(
      RTCSessionDescription(data['offer']['sdp'], data['offer']['type']),
    );
    if (videoUpgrade && _videoSender == null) await _readyToSendVideo();
    final answer = await connection!.createAnswer();
    await connection!.setLocalDescription(answer);
    Callora.socketService.emitMessage('make-answer', {
      'callId': callId,
      'answer': answer.toMap(),
    });
  }

  /// Receiver: answers the offered video line as one it may send on too.
  Future<void> _readyToSendVideo() async {
    for (final transceiver in await connection!.getTransceivers()) {
      if (transceiver.receiver.track?.kind != 'video') continue;
      await transceiver.setDirection(TransceiverDirection.SendRecv);
      if (localStream != null) {
        await transceiver.sender.setStreams([localStream!]);
      }
      _videoSender = transceiver.sender;
      return;
    }
  }

  /// Turns the camera on or off during a voice call (see [videoUpgrade]).
  /// `false` when it cannot: the other app is not set up for it, or there is
  /// no camera or no permission.
  Future<bool> setCameraOn(bool on) async {
    final sender = _videoSender;
    if (sender == null || localStream == null) return false;
    if (on && _cameraStream == null) {
      try {
        final camera = await navigator.mediaDevices
            .getUserMedia({'audio': false, 'video': videoConstraints ?? true});
        final track = camera.getVideoTracks().first;
        await localStream!.addTrack(track);
        await sender.replaceTrack(track);
        _cameraStream = camera;
        localRenderer?.srcObject = camera;
      } catch (e) {
        debugPrint('Camera unavailable: $e');
        return false;
      }
    } else {
      CallMediaControls.setVideoEnabled(localStream!, on);
    }
    sendCameraState(on);
    return true;
  }

  /// Adds an ICE candidate of the other side.
  Future<void> addIceCandidate(Map<String, dynamic> data) async {
    if (data['candidate'] == null) {
      throw Exception('Invalid ICE candidate received');
    }
    await connection!.addCandidate(RTCIceCandidate(
      data['candidate']['candidate'],
      data['candidate']['sdpMid'],
      data['candidate']['sdpMLineIndex'],
    ));
  }

  /// Releases the stream, the connection and the renderers, in that order.
  Future<void> close() async {
    _removeConnectListener?.call();
    _removeConnectListener = null;
    try {
      await _stateChannel?.close();
    } catch (_) {}
    _stateChannel = null;
    await CallMediaControls.stopStream(localStream);
    localStream = null;
    try {
      await _cameraStream?.dispose();
    } catch (_) {}
    _cameraStream = null;
    _videoSender = null;
    remoteVideoStream = null;
    await connection?.close();
    connection = null;
    CallMediaControls.disposeRenderer(localRenderer, 'Local');
    localRenderer = null;
    CallMediaControls.disposeRenderer(remoteRenderer, 'Remote');
    remoteRenderer = null;
    debugPrint('Renderers cleaned up');
  }
}
