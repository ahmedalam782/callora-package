import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:material_ui/material_ui.dart';

import '../callora.dart';

/// The caller's connection rules: wait up to 30 s for the other side, and when
/// the connection fails send a new offer up to [maxRetries] times, 3 s apart.
/// After that the error stays on screen with a Retry button.
///
/// The screen only says how to send a new offer ([resendOffer]) and when the
/// call is over; everything else (timers, counters, the error text) is here.
mixin ConnectionRetry<T extends StatefulWidget> on State<T> {
  Timer? _connectionTimeoutTimer;
  Timer? _retryTimer;

  /// The connection failed and the error is shown.
  bool connectionFailed = false;

  /// What went wrong, for the screen.
  String? errorMessage;

  /// Retries done so far.
  int retryCount = 0;

  /// A retry is under way: the call stays on screen with "Reconnecting…"
  /// instead of the error. Turns off once the connection is back.
  bool reconnecting = false;

  /// 10 tries: a phone that lost its network has time to get it back before
  /// the error shows.
  int get maxRetries => 10;

  bool get isCallEnded;
  bool get isDisposingCall;
  bool get isRemoteVideoOn;

  /// Creates and sends a new offer that restarts ICE.
  Future<void> resendOffer();

  /// Starts the wait for the connection.
  void startConnectionTimeout([Duration wait = const Duration(seconds: 30)]) {
    stopConnectionTimeout();
    _connectionTimeoutTimer = Timer(wait, () {
      // While reconnecting, the video flag is left over from before the drop.
      if (mounted &&
          (reconnecting || !isRemoteVideoOn) &&
          !isCallEnded &&
          !isDisposingCall) {
        handleConnectionError('Connection timeout');
      }
    });
  }

  void stopConnectionTimeout() {
    final timer = _connectionTimeoutTimer;
    if (timer != null && timer.isActive) {
      timer.cancel();
      _connectionTimeoutTimer = null;
    }
  }

  /// A connection error: retry, or show the error when retries are used up.
  void handleConnectionError(String error) {
    debugPrint('Connection error: $error');
    if (retryCount < maxRetries) {
      _scheduleRetry();
    } else {
      reconnecting = false;
      setConnectionError('Failed to establish connection: $error');
    }
  }

  void _scheduleRetry() {
    retryCount++;
    debugPrint('Scheduling retry $retryCount/$maxRetries');
    if (mounted) setState(() => reconnecting = true);
    stopRetryTimer();
    _retryTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && !isCallEnded && !isDisposingCall) {
        retryConnection();
      }
    });
  }

  /// Sends a new offer and waits again.
  Future<void> retryConnection() async {
    debugPrint('Retrying connection, attempt: $retryCount');
    try {
      await resendOffer();
      // An offer sent while the other phone was still coming back is lost:
      // while reconnecting, do not wait long before the next one.
      startConnectionTimeout(Duration(seconds: reconnecting ? 5 : 30));
      setState(() {
        connectionFailed = false;
        errorMessage = null;
      });
    } catch (e) {
      debugPrint('Retry failed: $e');
      handleConnectionError('Retry failed: $e');
    }
  }

  void stopRetryTimer() {
    final timer = _retryTimer;
    if (timer != null && timer.isActive) {
      timer.cancel();
      _retryTimer = null;
    }
  }

  /// Shows [message] on the screen and tells the app.
  void setConnectionError(String message) {
    Callora.reportError(message);
    if (mounted && !isDisposingCall) {
      setState(() {
        errorMessage = message;
        connectionFailed = true;
      });
    }
  }

  /// The user pressed Retry: start again with a fresh retry count.
  void retryFromUI() {
    if (retryCount >= maxRetries) retryCount = 0;
    retryConnection();
  }

  /// ICE state: connected stops the wait; failed or disconnected is an error.
  void handleIceConnectionState(RTCIceConnectionState state) {
    switch (state) {
      case RTCIceConnectionState.RTCIceConnectionStateConnected:
      case RTCIceConnectionState.RTCIceConnectionStateCompleted:
        debugPrint('ICE connection established');
        stopConnectionTimeout();
        retryCount = 0;
        if (mounted) {
          setState(() {
            connectionFailed = false;
            errorMessage = null;
            reconnecting = false;
          });
        }
      case RTCIceConnectionState.RTCIceConnectionStateFailed:
      case RTCIceConnectionState.RTCIceConnectionStateDisconnected:
        if (mounted && !isCallEnded && !isDisposingCall) {
          handleConnectionError('ICE connection failed');
        }
      default:
        break;
    }
  }

  /// Peer connection state: connected stops the wait; failed is an error.
  void handlePeerConnectionState(RTCPeerConnectionState state) {
    switch (state) {
      case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
        debugPrint('PeerConnection successfully connected');
        stopConnectionTimeout();
        retryCount = 0;
        if (mounted && reconnecting) setState(() => reconnecting = false);
      case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
      case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
        if (mounted && !isCallEnded && !isDisposingCall) {
          handleConnectionError('Peer connection failed');
        }
      default:
        break;
    }
  }
}
