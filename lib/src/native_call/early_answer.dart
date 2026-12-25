// Answering a call on the iPhone's own call screen while the app is in the
// background.
import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:material_ui/material_ui.dart';

import '../callora.dart';
import '../services/call_signals.dart';
import '../services/peer_session.dart';

/// The native CallKit Accept does not bring the app to the front, and a
/// backgrounded Flutter app draws no frames, so the call screen is not built
/// until the user opens the app. Until then nothing would answer the caller.
///
/// So, as soon as the call is answered here:
/// - `accept-call` is sent (the screen must not send it again: a second one
///   makes the server end the real call);
/// - for a **voice** call the WebRTC connection is made here too, without any
///   screen, so both people can talk right away. The screen takes it over with
///   [takeSession] when it is built;
/// - for a video call (or while the connection is still opening) the caller's
///   `offer` / `iceCandidate` are kept for the screen ([take]);
/// - a `callEnded` that arrives meanwhile is kept too, so the screen closes at
///   once instead of freezing on "connecting".
class EarlyAnswer {
  EarlyAnswer._();

  static final Map<String, _Pending> _pending = {};

  /// Sends the answer for [callId] and starts keeping / handling the caller's
  /// signals. [voice] calls also get their audio connection now.
  static void begin(String callId,
      {required bool voice, bool upgrade = false}) {
    if (_pending.containsKey(callId)) return;
    final socket = Callora.socketService;
    final pending = _Pending()..upgrade = upgrade;
    _pending[callId] = pending;
    for (final event in const ['offer', 'iceCandidate', 'callEnded']) {
      void listener(dynamic data) => _onMessage(callId, pending, event, data);
      pending.listeners[event] = listener;
      socket.onMessage(event, listener);
    }
    debugPrint('[calling] answered on the native screen: accept-call $callId');
    CallSignals.joinRoom(callId);
    CallSignals.acceptCall(callId);
    if (voice) unawaited(_openAudio(callId, pending));
  }

  /// Whether `accept-call` was already sent for [callId].
  static bool wasSent(String callId) => _pending.containsKey(callId);

  /// Whether the call ended while it was still waiting for its screen.
  static bool isOver(String callId) => _pending[callId]?.ended ?? false;

  /// Forgets a call that will never get a screen and closes what was opened.
  static void discard(String callId) => _drop(callId);

  /// The audio connection made here, ready for the call screen to use. Null
  /// when there is none (video call, or it is not open yet). The screen owns
  /// it from now on and must set `isActive` and the connection callbacks.
  static PeerSession? takeSession(String callId) {
    final pending = _pending[callId];
    if (pending == null) return null;
    pending.screenTookOver = true;
    final session = pending.session;
    pending.session = null;
    return session;
  }

  /// Hands over (and forgets) what arrived before the screen existed. What the
  /// connection made here already used is not included.
  static List<(String, dynamic)> take(String callId) {
    final pending = _pending[callId];
    if (pending == null) return const [];
    final messages = List.of(pending.messages);
    _drop(callId, keepSent: true);
    return messages;
  }

  /// The user pressed End on the native call page before the screen existed:
  /// tells the server and closes what was opened here.
  static Future<void> endByUser(
    String callId, {
    required String callerId,
    required String receiverId,
  }) async {
    final pending = _pending[callId];
    if (pending == null) return;
    CallSignals.endCall(
        receiverId: receiverId, callerId: callerId, callId: callId);
    await _finish(pending, 'cancelled', callId);
  }

  /// The server (or a VoIP push) says the call is over.
  static Future<void> markEnded(String callId) async {
    final pending = _pending[callId];
    if (pending == null) return;
    await _finish(pending, 'cancelled', callId);
  }

  static Future<void> _finish(
      _Pending pending, String reason, String callId) async {
    pending.messages.add(('callEnded', {'callId': callId, 'reason': reason}));
    final session = pending.session;
    pending.session = null;
    pending.ended = true;
    await session?.close();
  }

  static Future<void> _openAudio(String callId, _Pending pending) async {
    final session = PeerSession(
      callId: callId,
      video: false,
      videoUpgrade: pending.upgrade,
      audio: true,
      isActive: () => !pending.ended,
    );
    try {
      await session.openConnection(onTrack: (RTCTrackEvent _) {});
      await session.openMedia(audioOn: true);
      if (pending.ended || pending.screenTookOver) {
        await session.close();
        return;
      }
      pending.session = session;
      debugPrint('[calling] audio connection opened without the screen');
      // What arrived while the connection was opening.
      final waiting = List.of(pending.messages);
      pending.messages.removeWhere((m) => m.$1 != 'callEnded');
      for (final (event, data) in waiting) {
        if (event != 'callEnded') await _apply(pending, event, data);
      }
    } catch (e) {
      // The screen then does everything itself when it is built.
      debugPrint('[calling] headless audio failed, the screen will do it: $e');
      await session.close();
      pending.session = null;
    }
  }

  static void _onMessage(
      String callId, _Pending pending, String event, dynamic data) {
    if (pending.screenTookOver) return;
    if (event == 'callEnded') {
      final id = data is Map ? data['callId'] : null;
      if (id != null && '$id' != callId) return;
      final reason = data is Map ? data['reason'] : null;
      unawaited(_finish(pending, '${reason ?? 'cancelled'}', callId));
      return;
    }
    if (pending.session == null) {
      pending.messages.add((event, data));
      return;
    }
    unawaited(_apply(pending, event, data));
  }

  static Future<void> _apply(
      _Pending pending, String event, dynamic data) async {
    final session = pending.session;
    if (session == null || data is! Map) {
      pending.messages.add((event, data));
      return;
    }
    try {
      final map = Map<String, dynamic>.from(data);
      if (event == 'offer') {
        await session.answerOffer(map);
      } else if (event == 'iceCandidate') {
        await session.addIceCandidate(map);
      }
    } catch (e) {
      debugPrint('[calling] headless $event failed: $e');
    }
  }

  static void _drop(String callId, {bool keepSent = false}) {
    final pending = _pending[callId];
    if (pending == null) return;
    pending.listeners
        .forEach((event, fn) => Callora.socketService.offMessage(event, fn));
    pending.messages.clear();
    if (keepSent) {
      pending.listeners.clear();
    } else {
      unawaited(pending.session?.close());
      _pending.remove(callId);
    }
  }
}

class _Pending {
  /// The camera may be turned on later in this call.
  bool upgrade = false;

  final List<(String, dynamic)> messages = [];
  final Map<String, void Function(dynamic)> listeners = {};
  PeerSession? session;
  bool screenTookOver = false;
  bool ended = false;
}
