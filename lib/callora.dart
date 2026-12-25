library;

export 'src/callora.dart';
export 'src/socket_service.dart';
export 'src/audio_manger.dart' show CallSounds;
export 'src/widgets/calling_screen.dart';
export 'src/call_status.dart';
export 'src/widgets/caller_web_screen.dart';
export 'src/widgets/receive_calling_screen.dart';
export 'src/models/call_theme.dart';
export 'src/models/call_branding.dart';
export 'src/widgets/call_photo.dart' show CallPhotoCheck;
export 'src/widgets/contact_avatar.dart';
export 'src/models/call_labels.dart';
export 'src/models/call_payload.dart';
export 'src/models/call_end_reason.dart';
export 'src/widgets/call_ui.dart'
    show
        CallPalette,
        CallBackdrop,
        CallAvatar,
        CallHeader,
        CallStatusText,
        CallControl,
        CallActionButton,
        IncomingCallView,
        OutgoingCallView,
        ActiveCallView,
        EndedCallView;
export 'src/handle_incoming_call_notification.dart'
    show setupCallEvents, endNativeCall, endRingingNativeCalls;

import 'callora_platform_interface.dart';

class CalloraPlatformVersion {
  Future<String?> getPlatformVersion() {
    return CalloraPlatform.instance.getPlatformVersion();
  }
}
