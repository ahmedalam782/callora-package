import '../native_call/receiver_route.dart';
import '../services/call_signals.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../callora.dart';
import '../services/ringtone_controller.dart';
import '../handle_incoming_call_notification.dart' show isDuplicateIncoming;
import '../utils/close_own_route.dart';

class ReceiveCallScreen extends StatefulWidget {
  const ReceiveCallScreen({
    super.key,
    required this.callerId,
    required this.receiverId,
    required this.callType,
    required this.callerName,
    required this.callId,
    required this.receiverTheme,
    this.branding,
    this.callerImage,
  });

  final String callerId;
  final String receiverId;
  final String callerName;
  final String callType;
  final String callId;
  final ReceiverTheme? receiverTheme;
  final CallBranding? branding;

  /// Photo of the caller, shown as the avatar and a blurred background.
  final String? callerImage;

  @override
  State<ReceiveCallScreen> createState() => _ReceiveCallScreenState();

  /// The call was answered somewhere else (the notification or the native
  /// call screen): close this ring screen quietly. It must not pop through
  /// the navigator, because the call screen is already on top of it.
  static void dismissAnswered(String callId) =>
      _ReceiveCallScreenState._open[callId]?._dismissAnswered();
}

class _ReceiveCallScreenState extends State<ReceiveCallScreen> {
  // Call State
  bool isCallCanceled = false;
  bool _isDisposing = false;
  bool _isNavigating = false;

  // Timers
  Timer? _callTimeoutTimer;

  // Audio Management
  late final RingtoneController _ringtone =
      RingtoneController(isAllowed: () => mounted && !_isDisposing);

  // Socket listeners cleanup
  // Event name to its handler, so cleanup removes only this screen's own
  // listeners. `offMessage(event)` alone would also remove the call screen's
  // that opens right after Accept.
  final Map<String, Function(dynamic)> _socketListeners = {};

  /// Ring screens that are open, by call id.
  static final Map<String, _ReceiveCallScreenState> _open = {};

  void _dismissAnswered() {
    if (_isNavigating || _isDisposing) return;
    // Stops every later timer or socket event from closing a screen.
    _isNavigating = true;
    unawaited(_ringtone.stop());
    final route = ModalRoute.of(context);
    if (mounted && route != null) {
      Navigator.of(context).removeRoute(route);
    }
  }

  @override
  void initState() {
    super.initState();
    _open[widget.callId] = this;
    _initializeReceiveCallScreen();
  }

  /// تهيئة شاشة استقبال المكالمة
  Future<void> _initializeReceiveCallScreen() async {
    try {
      // 2. إعداد Socket listeners
      _setupSocketListeners();

      // 3. بدء الرنين
      await _ringtone.start();

      // 4. بدء مؤقت انتهاء المكالمة
      _startCallTimeout();

      debugPrint('ReceiveCallScreen initialized successfully');
    } catch (e) {
      debugPrint('Error initializing ReceiveCallScreen: $e');
      Callora.reportError('Failed to open incoming call: $e');
      _handleInitializationError();
    }
  }

  /// إعداد Socket listeners
  void _setupSocketListeners() {
    // Call Rejected listener
    Callora.socketService.onMessage('callRejected', _handleCallRejected);
    _socketListeners['callRejected'] = _handleCallRejected;

    // Call Missed listener
    Callora.socketService.onMessage('callMissed', _handleCallMissed);
    _socketListeners['callMissed'] = _handleCallMissed;

    // Call Ended listener (إضافي للأمان)
    Callora.socketService.onMessage('callEnded', _handleCallEnded);
    _socketListeners['callEnded'] = _handleCallEnded;

    debugPrint('Socket listeners setup completed');
  }

  /// معالجة رفض المكالمة
  void _handleCallRejected(dynamic data) {
    debugPrint("Call rejected: $data");
    if (!mounted || _isDisposing || _isNavigating) return;

    _closeCallScreen('Call was rejected');
  }

  /// معالجة فوات المكالمة
  void _handleCallMissed(dynamic data) {
    debugPrint("Call missed: $data");
    if (!mounted || _isDisposing || _isNavigating) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_isDisposing && !_isNavigating) {
        _closeCallScreen('Call was missed');
      }
    });
  }

  /// معالجة انتهاء المكالمة
  void _handleCallEnded(dynamic data) {
    debugPrint("Call ended: $data");
    if (!mounted || _isDisposing || _isNavigating) return;

    _closeCallScreen('Call ended');
  }

  /// بدء مؤقت انتهاء المكالمة
  void _startCallTimeout() {
    _stopCallTimeout(); // إيقاف أي مؤقت سابق

    _callTimeoutTimer = Timer(const Duration(seconds: 30), () {
      if (mounted && !_isDisposing && !_isNavigating) {
        debugPrint('Call timeout reached');
        _closeCallScreen('Call timeout');
      }
    });

    debugPrint('Call timeout timer started (30 seconds)');
  }

  /// إيقاف mؤقت انتهاء المكالمة
  void _stopCallTimeout() {
    if (_callTimeoutTimer != null && _callTimeoutTimer!.isActive) {
      _callTimeoutTimer!.cancel();
      _callTimeoutTimer = null;
      debugPrint('Call timeout timer stopped');
    }
  }

  /// معالجة خطأ التهيئة
  void _handleInitializationError() {
    if (mounted && !_isDisposing && !_isNavigating) {
      _closeCallScreen('Initialization error');
    }
  }

  /// إغلاق شاشة المكالمة
  void _closeCallScreen(String reason) async {
    if (_isNavigating || _isDisposing) return;

    _isNavigating = true;
    debugPrint('Closing call screen: $reason');

    // The native ring (sound, notification) may be running for the same call.
    unawaited(endNativeCall(widget.callId));

    // إيقاف الرنين فوراً
    await _ringtone.stop();

    // التنظيف
    await _cleanup();

    // إغلاق الشاشة
    if (mounted) closeOwnRoute(context);
  }

  /// رفض المكالمة
  Future<void> _declineCall() async {
    if (_isNavigating || _isDisposing) return;

    debugPrint('Declining call: ${widget.callId}');

    try {
      // إيقاف الرنين فوراً
      await _ringtone.stop();

      // إرسال رفض المكالمة
      CallSignals.joinRoom(widget.callId);
      CallSignals.rejectCall(
        callerId: widget.callerId,
        receiverId: widget.receiverId,
        callId: widget.callId,
      );

      // إغلاق الشاشة
      _closeCallScreen('Call declined by user');
    } catch (e) {
      debugPrint('Error declining call: $e');
      _closeCallScreen('Error declining call');
    }
  }

  /// قبول المكالمة
  Future<void> _acceptCall() async {
    if (_isNavigating || _isDisposing) return;

    debugPrint('Accepting call: ${widget.callId}');

    try {
      // Answered here: silence the native ring too, or it keeps ringing and
      // later turns into a "missed call".
      unawaited(endNativeCall(widget.callId));

      // إيقاف الرنين فوراً
      await _ringtone.stop();

      // التنقل لشاشة المكالمة
      await _acceptCallWithSocket(
        callerName: widget.callerName,
        callId: widget.callId,
        callerId: widget.callerId,
        receiverId: widget.receiverId,
        callType: widget.callType,
      );
    } catch (e) {
      debugPrint('Error accepting call: $e');
      Callora.reportError('Failed to accept call: $e');
      _closeCallScreen('Error accepting call');
    }
  }

  /// قبول المكالمة عبر Socket والتنقل
  Future<void> _acceptCallWithSocket({
    required String callId,
    required String callType,
    required String receiverId,
    required String callerId,
    required String callerName,
  }) async {
    if (_isNavigating) return;

    _isNavigating = true;
    // Mark as accepted so a later native/recovery path cannot open it again.
    isDuplicateIncoming('accept', callId);

    try {
      // التحقق من صحة NavigatorKey
      if (Callora.navigatorKey?.currentState == null) {
        throw Exception('Navigator key is not available');
      }

      // التنقل لشاشة المكالمة
      await Callora.navigatorKey!.currentState!.pushReplacement(
        receiverCallRoute(
          callerId: callerId,
          receiverId: receiverId,
          callId: callId,
          callType: callType,
          callerName: callerName,
          callerImage: widget.callerImage,
          receiverTheme: widget.receiverTheme,
          branding: widget.branding,
        ),
      );

      debugPrint('Successfully navigated to ReceiverScreen');
    } catch (e) {
      debugPrint('Error navigating to call screen: $e');
      _isNavigating = false;
      throw Exception('Failed to accept call: $e');
    }
  }

  /// تنظيف الموارد
  Future<void> _cleanup() async {
    if (_isDisposing) return;

    _isDisposing = true;
    debugPrint('Cleaning up ReceiveCallScreen resources');

    try {
      // إيقاف كل المؤقتات
      _stopCallTimeout();
      await _ringtone.stop();

      // تنظيف Socket listeners
      _cleanupSocketListeners();

      // تنظيف AudioManager
      await _ringtone.stop();

      debugPrint('ReceiveCallScreen cleanup completed');
    } catch (e) {
      debugPrint('Error during cleanup: $e');
    }
  }

  /// تنظيف Socket listeners
  void _cleanupSocketListeners() {
    for (final entry in _socketListeners.entries) {
      try {
        Callora.socketService.offMessage(entry.key, entry.value);
      } catch (e) {
        debugPrint('Error removing socket listener ${entry.key}: $e');
      }
    }
    _socketListeners.clear();
    debugPrint('Socket listeners cleaned up');
  }

  @override
  Widget build(BuildContext context) {
    final busy = _isNavigating || _isDisposing;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: IncomingCallView(
          name: widget.callerName,
          imageUrl: widget.callerImage,
          isVideo: widget.callType == 'video',
          palette: CallPalette.receiver(
            brightness: MediaQuery.platformBrightnessOf(context),
            widget.receiverTheme,
            branding: widget.branding,
          ),
          branding: widget.branding,
          busy: busy,
          onAccept: _acceptCall,
          onDecline: _declineCall,
        ),
      ),
    );
  }

  @override
  void dispose() {
    debugPrint('Disposing ReceiveCallScreen');
    if (_open[widget.callId] == this) _open.remove(widget.callId);
    if (!_isDisposing) {
      _cleanup();
    }
    super.dispose();
  }
}
