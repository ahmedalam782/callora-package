import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:material_ui/material_ui.dart';

import '../models/call_labels.dart';
import 'call_ui.dart';
import 'video_call/draggable_self_view.dart';
import 'video_call/remote_video_layer.dart';
import 'video_call/video_call_failed_view.dart';
import 'video_call/video_call_title.dart';
import 'video_call/video_controls_dock.dart';
import 'video_call/video_edge_fades.dart';
import 'video_call/local_video_layer.dart';
import 'video_call/video_small_preview.dart';
import 'video_call/video_flip_button.dart';
import 'video_call/video_swap.dart';

/// A video call: the other person full screen, your own camera in a corner,
/// and one control bar. With [connectionFailed] it shows the error with End
/// and Retry instead. Each part is its own widget in `video_call/`.
class VideoCallView extends StatelessWidget {
  const VideoCallView({
    super.key,
    required this.name,
    required this.duration,
    required this.palette,
    this.imageUrl,
    required this.remoteRenderer,
    required this.localRenderer,
    required this.isRemoteVideoOn,
    this.isRemoteCameraOn = true,
    this.isConnected = false,
    this.reconnecting = false,
    required this.isFrontCameraSelected,
    required this.isAudioOn,
    required this.isVideoOn,
    required this.isSpeakerOn,
    required this.onToggleMic,
    required this.onToggleCamera,
    required this.onSwitchCamera,
    required this.onToggleSpeaker,
    required this.onEndCall,
    this.connectionFailed = false,
    this.errorMessage,
    this.onRetry,
    this.voiceCall = false,
  });

  /// A voice call shown here so the camera can be turned on: it says
  /// "Connecting…", not that video is on its way.
  final bool voiceCall;

  final String name;
  final String duration;
  final CallPalette palette;
  final String? imageUrl;
  final RTCVideoRenderer? remoteRenderer;
  final RTCVideoRenderer? localRenderer;
  final bool isRemoteVideoOn;

  /// The other side's camera is on; when it is off the avatar shows instead.
  final bool isRemoteCameraOn;

  /// The phones are connected: the time shows even if the other side sends no
  /// video (its avatar shows instead).
  final bool isConnected;

  /// The connection dropped and is being restored: shows "Reconnecting…".
  final bool reconnecting;
  final bool isFrontCameraSelected;
  final bool isAudioOn;
  final bool isVideoOn;
  final bool isSpeakerOn;
  final VoidCallback onToggleMic;
  final VoidCallback onToggleCamera;
  final VoidCallback onSwitchCamera;
  final VoidCallback onToggleSpeaker;
  final VoidCallback onEndCall;
  final bool connectionFailed;
  final String? errorMessage;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    if (connectionFailed) {
      return VideoCallFailedView(
        name: name,
        palette: palette,
        imageUrl: imageUrl,
        errorMessage: errorMessage,
        onEndCall: onEndCall,
        onRetry: onRetry,
      );
    }
    final labels = CallLabels.current;
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final remote = remoteRenderer;
    final local = localRenderer;
    final remoteShowing = isRemoteVideoOn && isRemoteCameraOn && remote != null;
    final cameraOff = isRemoteVideoOn && !isRemoteCameraOn;
    final youTag =
        RegExp(r'[\u0600-\u06FF]').hasMatch(labels.end) ? 'أنت' : 'You';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: callOverlayStyle,
      // Tap the small picture to swap it with the big one.
      child: VideoSwap(
        builder: (context, swapped, toggleSwap) {
          // Over a picture (theirs, or yours when it is swapped to full screen) the
          // bars are dark so they can be read on any picture. With no picture the
          // screen follows the phone, light or dark, like the voice call.
          final overVideo =
              remoteShowing || (swapped && local != null && isVideoOn);
          final p = overVideo ? palette.onDark() : palette;
          return Stack(
            fit: StackFit.expand,
            children: [
              // The big picture. Normally the other person (their avatar until
              // their video arrives); swapped, your own camera.
              CallBackdrop(
                imageUrl: imageUrl,
                seed: name,
                palette: p,
                child: Center(
                  child: swapped
                      ? const Icon(
                          Icons.videocam_off_rounded,
                          color: Colors.white54,
                          size: 48,
                        )
                      : reconnecting
                          // The spinner takes the middle of the screen.
                          ? const SizedBox.shrink()
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CallAvatar(
                                  name: name,
                                  palette: p,
                                  imageUrl: imageUrl,
                                  // Smaller sideways, clear of the buttons.
                                  size:
                                      (MediaQuery.sizeOf(context).shortestSide *
                                              0.34)
                                          .clamp(96.0, 168.0),
                                  showOrbit: false,
                                ),
                                if (cameraOff) ...[
                                  const SizedBox(height: 28),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.videocam_off_rounded,
                                          size: 20, color: p.mutedText),
                                      const SizedBox(width: 8),
                                      Text(
                                        labels.cameraOff,
                                        style: TextStyle(
                                          color: p.mutedText,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                ),
              ),
              if (!swapped && remoteShowing) RemoteVideoLayer(remote: remote),
              if (swapped && local != null && isVideoOn)
                LocalVideoLayer(
                  renderer: local,
                  mirror: isFrontCameraSelected,
                ),
              if (overVideo) const VideoEdgeFades(),
              if (reconnecting)
                Positioned.fill(
                  child: ColoredBox(
                    color: p.ground.withValues(alpha: overVideo ? 0.66 : 0.82),
                    child: Center(
                      child:
                          _Reconnecting(label: labels.reconnecting, palette: p),
                    ),
                  ),
                ),
              PositionedDirectional(
                top: top + 16,
                start: 16,
                end: 72,
                child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: VideoCallTitle(
                      name: name,
                      imageUrl: imageUrl,
                      palette: overVideo ? null : p,
                      timerText: reconnecting
                          ? labels.reconnecting
                          : (isConnected
                              ? duration
                              : (voiceCall
                                  ? labels.connecting
                                  : labels.connectingVideo)),
                      showDot: isConnected && !reconnecting,
                    )),
              ),
              // Swapped, your own camera is big: its flip button moves up here.
              if (swapped && local != null && isVideoOn)
                Positioned(
                  top: top + 16,
                  right: 16,
                  child: VideoFlipButton(
                    label: labels.flipCamera,
                    onTap: onSwitchCamera,
                  ),
                ),
              // The small picture: drag it anywhere, it snaps to a corner, tap
              // it to swap. Normally your own camera (gone while it is off);
              // swapped, the other person.
              if (!swapped && local != null && isVideoOn)
                Positioned.fill(
                  child: DraggableSelfView(
                    topInset: top + 90,
                    bottomInset: bottom + 150,
                    child: GestureDetector(
                      onTap: toggleSwap,
                      child: VideoSmallPreview(
                        renderer: local,
                        showVideo: true,
                        mirror: isFrontCameraSelected,
                        tag: youTag,
                        placeholderIcon: Icons.videocam_off_rounded,
                        flipLabel: labels.flipCamera,
                        onSwitchCamera: onSwitchCamera,
                      ),
                    ),
                  ),
                ),
              if (swapped && remote != null)
                Positioned.fill(
                  child: DraggableSelfView(
                    topInset: top + 110,
                    bottomInset: bottom + 140,
                    child: GestureDetector(
                      onTap: toggleSwap,
                      child: VideoSmallPreview(
                        renderer: remote,
                        showVideo: remoteShowing,
                        mirror: false,
                        tag: name,
                        placeholderIcon: Icons.person_rounded,
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: bottom + 20,
                child: Center(
                  child: VideoControlsDock(
                    palette: p,
                    isVideoOn: isVideoOn,
                    isAudioOn: isAudioOn,
                    isSpeakerOn: isSpeakerOn,
                    onToggleCamera: onToggleCamera,
                    onToggleMic: onToggleMic,
                    onToggleSpeaker: onToggleSpeaker,
                    onEndCall: onEndCall,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The centre of the screen while the other side's connection is lost.
class _Reconnecting extends StatelessWidget {
  const _Reconnecting({required this.label, required this.palette});

  final String label;
  final CallPalette palette;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: label,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 52,
            height: 52,
            child: CircularProgressIndicator(
              strokeWidth: 5,
              color: palette.text,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            label,
            style: TextStyle(
              color: palette.text,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
