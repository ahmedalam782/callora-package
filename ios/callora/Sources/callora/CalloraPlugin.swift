import Flutter
import UIKit
import CallKit
import AVFoundation
import PushKit

public class CalloraPlugin: NSObject, FlutterPlugin {

    // MARK: - Properties
    private var callProvider: CXProvider?
    private var callController = CXCallController()
    private var methodChannel: FlutterMethodChannel?
    private let channelName = "com.alam.callora/call"
    private var activeCalls: [UUID: Call] = [:]
    /// Single instance: PushKit (AppDelegate) can deliver a call before Flutter exists.
    public static let shared = CalloraPlugin()
    /// Events (accept / decline / end) held until Dart has installed its handler.
    private var dartReady = false
    private var pendingEvents: [(String, [String: Any])] = []
    /// Calls the app ended itself (answered or closed in Flutter). CallKit still
    /// reports them as an End action, which must not reach Dart as a rejection:
    /// that would reject a call the user has just answered.
    private var endedByApp: Set<UUID> = []
    /// Calls (by callId) a VoIP push rang. The server pushes their cancel too.
    private var pushRung: Set<String> = []
    /// How long a ringing call Dart wants closed waits for that cancel push.
    private static let cancelPushWait: TimeInterval = 2
    public private(set) static var voipToken: String?

    // MARK: - Region Check (MIIT China regulation: CallKit UI must be disabled in China)
    private var isRegionChina: Bool {
        let regionCode: String?
        if #available(iOS 16.0, *) {
            regionCode = Locale.current.region?.identifier
        } else {
            regionCode = Locale.current.regionCode
        }
        return regionCode == "CN"
    }

    // MARK: - Call Model
    struct Call {
        let uuid: UUID
        let handle: String
        let isVideo: Bool
        var isOutgoing: Bool
        let callId: String
        let callerId: String
        let receiverId: String
        let callerName: String
        let callType: String // إضافة callType
        /// The caller's photo URL (may be empty); handed to the in-app call screen.
        var callerImage: String = ""
    }

    // MARK: - Flutter Plugin Registration
    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = CalloraPlugin.shared
        let channel = FlutterMethodChannel(name: instance.channelName, binaryMessenger: registrar.messenger())
        registrar.addMethodCallDelegate(instance, channel: channel)
        instance.methodChannel = channel

    }

    private override init() {
        super.init()
        setupCallKit()
    }

    /// Sends [method] to Dart, or keeps it until Dart is ready (cold start).
    private func emit(_ method: String, _ args: [String: Any]) {
        if dartReady, let channel = methodChannel {
            channel.invokeMethod(method, arguments: args)
        } else {
            pendingEvents.append((method, args))
        }
    }

    private func flushPendingEvents() {
        dartReady = true
        let events = pendingEvents
        pendingEvents.removeAll()
        for (method, args) in events {
            methodChannel?.invokeMethod(method, arguments: args)
        }
    }

    private func resolveUUID(_ value: String) -> UUID? {
        if let uuid = UUID(uuidString: value) { return uuid }
        return activeCalls.values.first(where: { $0.callId == value })?.uuid
    }

    /// Called by the AppDelegate for every VoIP push. Must report to CallKit
    /// right away, otherwise iOS kills the app and stops VoIP pushes.
    public func handleVoipPush(_ payload: [AnyHashable: Any], completion: @escaping () -> Void) {
        let dict = payload as? [String: Any] ?? [:]
        let nested = dict["data"] as? [String: Any] ?? [:]
        func str(_ key: String) -> String? {
            (dict[key] ?? nested[key]).flatMap { "\($0)" }
        }
        let callId = str("callId") ?? str("callUUID") ?? UUID().uuidString
        // Signed out: the app saves the user id in shared_preferences (stored
        // in UserDefaults under the "flutter." prefix) and removes it on logout.
        // A push for an old account must not ring. PushKit still needs a
        // reported call, so show nothing real: report and end at once.
        let savedUser = UserDefaults.standard.string(forKey: "flutter.callora.user_id") ?? ""
        if savedUser.isEmpty {
            reportPlaceholderCallAndEnd(completion: completion)
            return
        }
        // The caller hung up: end the ring instead of ringing again.
        let endedStatuses: Set<String> = [
            "callcancelled", "callcanceled", "cancelled", "canceled",
            "callended", "ended", "callmissed", "missed",
            "calltimeout", "timeout", "callrejected", "rejected"
        ]
        for key in ["callStatus", "status", "type", "event"] {
            if let raw = str(key) {
                let value = raw.lowercased()
                    .replacingOccurrences(of: "_", with: "")
                    .replacingOccurrences(of: "-", with: "")
                    .replacingOccurrences(of: " ", with: "")
                if endedStatuses.contains(value) {
                    endCallFromPush(callId: callId, completion: completion)
                    return
                }
            }
        }
        let callType = str("callType") ?? ((str("isVideo") == "true" || str("isVideo") == "1") ? "video" : "voice")
        showIncomingCall(
            uuidString: str("callUUID") ?? callId,
            callerName: str("callerName") ?? "Incoming call",
            callerHandle: str("callerHandle") ?? incomingCallText(),
            isVideo: callType == "video",
            callId: callId,
            callerId: str("callerId") ?? "",
            receiverId: str("receiverId") ?? "",
            callType: callType,
            callerImage: ["callerImage", "callerAvatar", "callerPhoto", "avatar", "image"]
                .compactMap { str($0) }.first(where: { !$0.isEmpty }) ?? "",
            completion: completion
        )
    }

    /// The line under the caller's name on the CallKit page, in the app's
    /// language. A VoIP push can arrive with the app closed, so Flutter cannot
    /// be asked; the app saves its language with shared_preferences, which
    /// stores it in UserDefaults under the "flutter." prefix.
    private func incomingCallText() -> String {
        let language = UserDefaults.standard.string(forKey: "flutter.callora.language")
        return language == "ar" ? "مكالمة واردة" : "Incoming call"
    }

    /// A VoIP push that says the call is over. PushKit requires every VoIP push
    /// to report a call to CallKit, so when nothing is ringing a call is shown
    /// and ended at once.
    private func endCallFromPush(callId: String, completion: @escaping () -> Void) {
        if let existing = activeCalls.values.first(where: { $0.callId == callId }) {
            // The push has to report a call: report this one, which CallKit
            // refuses and shows nothing for, then end it.
            let update = CXCallUpdate()
            update.remoteHandle = CXHandle(type: .generic, value: existing.handle)
            update.localizedCallerName = existing.callerName
            callProvider?.reportNewIncomingCall(with: existing.uuid, update: update) { [weak self] _ in
                self?.callProvider?.reportCall(with: existing.uuid, endedAt: Date(), reason: .remoteEnded)
                completion()
            }
            activeCalls.removeValue(forKey: existing.uuid)
            // Answered on the CallKit page and then cancelled: the call screen
            // (or the answer kept for it) must close too, or it freezes.
            if existing.isOutgoing {
                emit("callEndedRemotely", ["callId": existing.callId])
            }
            return
        }
        reportPlaceholderCallAndEnd(completion: completion)
    }

    /// Satisfies PushKit's rule that every VoIP push reports a call, for a push
    /// that has nothing to ring (the call is over, or already ringing). The
    /// call is ended again at once. Ignoring the rule makes iOS stop
    /// delivering VoIP pushes to the app.
    private func reportPlaceholderCallAndEnd(completion: @escaping () -> Void) {
        let uuid = UUID()
        let update = CXCallUpdate()
        update.remoteHandle = CXHandle(type: .generic, value: "Call")
        callProvider?.reportNewIncomingCall(with: uuid, update: update) { [weak self] error in
            if error == nil {
                self?.callProvider?.reportCall(with: uuid, endedAt: Date(), reason: .remoteEnded)
            }
            completion()
        }
    }

    public func updateVoipToken(_ token: String?) {
        CalloraPlugin.voipToken = token
    }

    // MARK: - Handle Method Calls
    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any]

        switch call.method {
        case "showIncomingCall":
            guard
                let args = args,
                let uuidString = args["callUUID"] as? String,
                let callerName = args["callerName"] as? String,
                let callerHandle = args["callerHandle"] as? String,
                let isVideo = args["isVideo"] as? Bool,
                let callId = args["callId"] as? String,
                let callerId = args["callerId"] as? String,
                let receiverId = args["receiverId"] as? String,
                let callType = args["callType"] as? String
            else {
                result(FlutterError(code: "INVALID_ARGUMENTS", message: "Missing or invalid call parameters", details: nil))
                return
            }
            showIncomingCall(uuidString: uuidString, callerName: callerName, callerHandle: callerHandle, isVideo: isVideo, callId: callId, callerId: callerId, receiverId: receiverId, callType: callType, callerImage: (args["callerImage"] as? String) ?? "")
            result(nil)

        case "ready":
            flushPendingEvents()
            result(nil)

        case "getVoipToken":
            result(CalloraPlugin.voipToken)

        case "getBundleId":
            // The app this VoIP token belongs to: the server needs it to pick the
            // right APNs topic ("<bundle id>.voip"). A token only works with the
            // topic of the app that registered it.
            result(Bundle.main.bundleIdentifier)

        case "activeCalls":
            // Lets Dart ask whether a call is already ringing or answered here,
            // for example one shown by a VoIP push before Flutter started.
            let list: [[String: Any]] = activeCalls.values.map { call -> [String: Any] in
                return [
                    "id": call.callId,
                    "isAccepted": call.isOutgoing,
                    "extra": [
                        "callId": call.callId,
                        "callerId": call.callerId,
                        "receiverId": call.receiverId,
                        "callerName": call.callerName,
                        "callType": call.callType,
                        "callerImage": call.callerImage
                    ] as [String: Any]
                ]
            }
            result(list)

        case "endCall":
            guard
                let args = args,
                let uuidString = args["callUUID"] as? String,
                let uuid = resolveUUID(uuidString)
            else {
                result(FlutterError(code: "INVALID_ARGUMENTS", message: "Missing or invalid callUUID", details: nil))
                return
            }
            endCallFromDart(uuid: uuid)
            result(nil)

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - Setup CallKit
    private func setupCallKit() {
        let savedAppName = UserDefaults.standard.string(forKey: "flutter.callora.app_name") ?? ""
        let configuration: CXProviderConfiguration
        if !savedAppName.isEmpty {
            configuration = CXProviderConfiguration(localizedName: savedAppName)
        } else {
            configuration = CXProviderConfiguration()
        }
        configuration.supportsVideo = true
        configuration.maximumCallGroups = 1
        configuration.maximumCallsPerCallGroup = 1
        configuration.supportedHandleTypes = [.generic, .phoneNumber]

        configuration.ringtoneSound = "ringtone.caf"

        // Saved branding logoAsset wins when set, followed by a "call_icon"
        // asset-catalog entry, or a template extracted from AppIcon.
        if let icon = Self.callIconFromSavedBranding() ?? UIImage(named: "call_icon") ?? Self.callIconFromAppIcon() {
            configuration.iconTemplateImageData = icon.pngData()
        }

        callProvider = CXProvider(configuration: configuration)
        callProvider?.setDelegate(self, queue: nil)
    }

    /// Loads a CallKit template icon from the Flutter asset saved by
    /// `CallSessionStore.saveBranding`, if one was provided.
    private static func callIconFromSavedBranding() -> UIImage? {
        guard let asset = UserDefaults.standard.string(forKey: "flutter.callora.logo_asset"),
              !asset.isEmpty else { return nil }
        if let catalogImage = UIImage(named: asset) {
            return catalogImage
        }
        let key = FlutterDartProject.lookupKey(forAsset: asset)
        if let path = Bundle.main.path(forResource: key, ofType: nil),
           let image = UIImage(contentsOfFile: path) {
            return image
        }
        return nil
    }

    /// CallKit uses only the alpha of this image (a 40 pt template). The app icon
    /// is opaque, so the light shape in it (the white logo) becomes the opaque
    /// part and the colored background becomes transparent.
    private static func callIconFromAppIcon() -> UIImage? {
        var names: [String] = []
        if let icons = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any],
           let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
           let files = primary["CFBundleIconFiles"] as? [String] {
            names = files.reversed()
        }
        names.append("AppIcon60x60")
        guard let source = names.lazy.compactMap({ UIImage(named: $0) }).first,
              let cgImage = source.cgImage else { return nil }

        let side = 120
        let bytesPerRow = side * 4
        let count = side * bytesPerRow
        let pixels = UnsafeMutablePointer<UInt8>.allocate(capacity: count)
        defer { pixels.deallocate() }
        pixels.initialize(repeating: 0, count: count)

        let space = CGColorSpaceCreateDeviceRGB()
        let info = CGImageAlphaInfo.premultipliedLast.rawValue
        guard let context = CGContext(data: pixels, width: side, height: side,
                                      bitsPerComponent: 8, bytesPerRow: bytesPerRow,
                                      space: space, bitmapInfo: info) else { return nil }
        context.interpolationQuality = .high
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))

        // Premultiplied white: color and alpha are the same value.
        for i in stride(from: 0, to: count, by: 4) {
            let alpha = Int(pixels[i + 3])
            let light = Int(min(pixels[i], pixels[i + 1], pixels[i + 2]))
            let value = UInt8(light * alpha / 255)
            pixels[i] = value; pixels[i + 1] = value; pixels[i + 2] = value
            pixels[i + 3] = value
        }
        guard let output = context.makeImage() else { return nil }
        return UIImage(cgImage: output, scale: 3, orientation: .up)
    }

    // MARK: - Configure Audio Session
    /// Sets what kind of audio a call uses. It does not activate the session:
    /// CallKit does that, and only a session already set up for a call gets the
    /// microphone and the speaker when the app is in the background or was
    /// started by the push. Without this a call answered on the system call
    /// page connected with no sound.
    private func configureAudioSession(isVideo: Bool) {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: isVideo ? .videoChat : .voiceChat, options: [.allowBluetoothHFP])
        } catch {
            print("Failed to configure AVAudioSession: \(error)")
        }
    }

    // MARK: - Show Incoming Call
    private func showIncomingCall(uuidString: String, callerName: String, callerHandle: String, isVideo: Bool, callId: String, callerId: String, receiverId: String, callType: String, callerImage: String = "", completion: (() -> Void)? = nil) {
        // Only a VoIP push has a completion.
        if completion != nil { pushRung.insert(callId) }
        // The same call can arrive by VoIP push, FCM and socket: show it once.
        if let existing = activeCalls.values.first(where: { $0.callId == callId }) {
            // From a VoIP push, a call must still be reported to CallKit.
            // Report the call CallKit already has, with its own UUID: CallKit
            // refuses it (callUUIDAlreadyExists), shows nothing, and PushKit is
            // satisfied. A new placeholder call would flash a fake "Call"
            // banner next to the real one.
            if let completion = completion {
                let update = CXCallUpdate()
                update.remoteHandle = CXHandle(type: .generic, value: existing.handle)
                update.localizedCallerName = existing.callerName
                callProvider?.reportNewIncomingCall(with: existing.uuid, update: update) { [weak self] error in
                    if error == nil {
                        // CallKit did not know it after all: do not leave a
                        // second ring behind.
                        self?.callProvider?.reportCall(with: existing.uuid, endedAt: Date(), reason: .remoteEnded)
                    }
                    completion()
                }
            }
            return
        }
        let uuid = UUID(uuidString: uuidString) ?? UUID()

        let call = Call(uuid: uuid, handle: callerHandle, isVideo: isVideo, isOutgoing: false, callId: callId, callerId: callerId, receiverId: receiverId, callerName: callerName, callType: callType, callerImage: callerImage)
        activeCalls[uuid] = call

        let handle = CXHandle(type: .generic, value: callerHandle)
        let update = CXCallUpdate()
        update.remoteHandle = handle
        update.hasVideo = isVideo
        update.localizedCallerName = callerName

        // In China, CallKit UI is not allowed per MIIT regulations.
        // Report to CallKit to satisfy PushKit requirement, then immediately end and notify Flutter.
        if isRegionChina {
            callProvider?.reportNewIncomingCall(with: uuid, update: update) { [weak self] error in
                if error == nil {
                    self?.callProvider?.reportCall(with: uuid, endedAt: Date(), reason: .remoteEnded)
                }
                self?.activeCalls.removeValue(forKey: uuid)
                completion?()
                self?.emit("callReceived", [
                    "callUUID": uuidString,
                    "callId": callId,
                    "callerId": callerId,
                    "receiverId": receiverId,
                    "callerName": callerName,
                    "callerHandle": callerHandle,
                    "isVideo": isVideo,
                    "callType": callType
                ])
            }
            return
        }

        callProvider?.reportNewIncomingCall(with: uuid, update: update) { [weak self] error in
            if let error = error {
                print("Error reporting incoming call: \(error.localizedDescription)")
                self?.activeCalls.removeValue(forKey: uuid)
            } else {
                print("Incoming call successfully reported.")
                self?.endIfUnanswered(uuid: uuid, after: CalloraPlugin.ringDuration)
            }
            completion?()
        }
    }

    /// How long an incoming call rings before it counts as missed.
    private static let ringDuration: TimeInterval = 30

    /// CallKit keeps ringing until the user acts, and with the app terminated
    /// there is no Dart code to stop it. After [after] seconds, a call that
    /// was not answered is ended as unanswered (shows as missed in Recents).
    private func endIfUnanswered(uuid: UUID, after seconds: TimeInterval) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            guard let self = self, let call = self.activeCalls[uuid], !call.isOutgoing else { return }
            self.callProvider?.reportCall(with: uuid, endedAt: Date(), reason: .unanswered)
            self.activeCalls.removeValue(forKey: uuid)
        }
    }

    // MARK: - End Call
    /// A ringing call a push rang is cancelled twice: on the socket and by a
    /// push. Closing it on the socket first leaves the push nothing to report,
    /// and iOS demands a call for every push: a fake "Call" banner flashed. So
    /// the push gets a moment to close it; if none comes, it is closed here.
    private func endCallFromDart(uuid: UUID) {
        guard let call = activeCalls[uuid], !call.isOutgoing, pushRung.contains(call.callId) else {
            endCall(uuid: uuid)
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + CalloraPlugin.cancelPushWait) { [weak self] in
            guard let self = self, let call = self.activeCalls[uuid], !call.isOutgoing else { return }
            self.endCall(uuid: uuid)
        }
    }

    private func endCall(uuid: UUID) {
        // In China, CallKit is not active, so just clean up and notify Flutter
        if isRegionChina {
            if let call = activeCalls[uuid] {
                emit("callEnded", [
                    "callUUID": call.uuid.uuidString,
                    "callId": call.callId,
                    "callerId": call.callerId,
                    "receiverId": call.receiverId,
                    "callerName": call.callerName,
                    "callType": call.callType
                ])
            }
            activeCalls.removeValue(forKey: uuid)
            return
        }

        let endCallAction = CXEndCallAction(call: uuid)
        let transaction = CXTransaction(action: endCallAction)
        endedByApp.insert(uuid)
        callController.request(transaction) { [weak self] error in
            if let error = error {
                self?.endedByApp.remove(uuid)
                // Error 4 = unknownCallUUID: CallKit already ended it (answered
                // and handed over, or ended earlier). Nothing is left to end.
                if (error as NSError).domain == CXErrorDomainRequestTransaction,
                   (error as NSError).code == CXErrorCodeRequestTransactionError.unknownCallUUID.rawValue {
                    self?.activeCalls.removeValue(forKey: uuid)
                } else {
                    print("Error ending call: \(error.localizedDescription)")
                }
            } else {
                print("Call end request sent successfully.")
                self?.activeCalls.removeValue(forKey: uuid)
            }
        }
    }
}

// MARK: - CXProviderDelegate
extension CalloraPlugin: CXProviderDelegate {
    public func providerDidReset(_ provider: CXProvider) {
        activeCalls.removeAll()
    }

    public func provider(_ provider: CXProvider, perform action: CXAnswerCallAction) {
        print("Call accepted at native side")
        configureAudioSession(isVideo: activeCalls[action.callUUID]?.isVideo ?? false)

        if var call = activeCalls[action.callUUID] {
            call.isOutgoing = true // "answered": a later End reports callEnded, not callRejected
            emit("callAccepted", [
                "callUUID": call.uuid.uuidString,
                "callId": call.callId,
                "callerId": call.callerId,
                "receiverId": call.receiverId,
                "callerName": call.callerName,
                "callType": call.callType,
                "callerImage": call.callerImage
            ])
            activeCalls[action.callUUID] = call
        } else {
            emit("callAccepted", [
                "callUUID": action.callUUID.uuidString
            ])
        }

        action.fulfill()
    }

    public func provider(_ provider: CXProvider, perform action: CXEndCallAction) {
        print("Call ended or rejected at native side")

        // The app ended this call itself: nothing to tell Dart.
        if endedByApp.remove(action.callUUID) != nil {
            activeCalls.removeValue(forKey: action.callUUID)
            action.fulfill()
            return
        }

        // Declined or ended from the system screen while the app is in the
        // background: stay awake long enough to tell the other side.
        stayAwake(seconds: 10)

        if let call = activeCalls[action.callUUID] {
            let accepted = call.isOutgoing
            let eventName = accepted ? "callEnded" : "callRejected"

            emit(eventName, [
                "callUUID": call.uuid.uuidString,
                "callId": call.callId,
                "callerId": call.callerId,
                "receiverId": call.receiverId,
                "callerName": call.callerName,
                "callType": call.callType
            ])

            activeCalls.removeValue(forKey: action.callUUID)
        } else {
            emit("callRejected", [
                "callUUID": action.callUUID.uuidString
            ])
        }

        action.fulfill()
    }

    /// Asks iOS not to suspend the app for a short while.
    private func stayAwake(seconds: TimeInterval) {
        var task = UIBackgroundTaskIdentifier.invalid
        let end = {
            if task != .invalid {
                UIApplication.shared.endBackgroundTask(task)
                task = .invalid
            }
        }
        task = UIApplication.shared.beginBackgroundTask(withName: "callora.call-end",
                                                        expirationHandler: end)
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: end)
    }

    public func provider(_ provider: CXProvider, timedOutPerforming action: CXAction) {
        action.fail()
    }

    public func provider(_ provider: CXProvider, didActivate audioSession: AVAudioSession) {
        print("Audio session activated: \(audioSession.category.rawValue), \(audioSession.mode.rawValue)")
        if let rtcAudioSession = NSClassFromString("RTCAudioSession") as? NSObject.Type {
            let shared = rtcAudioSession.perform(NSSelectorFromString("sharedInstance")).takeUnretainedValue() as! NSObject
            shared.perform(NSSelectorFromString("audioSessionDidActivate:"), with: audioSession)
            shared.setValue(true, forKey: "isAudioEnabled")
            print("Notified RTCAudioSession successfully")
        } else {
            print("RTCAudioSession not found")
        }
    }

    public func provider(_ provider: CXProvider, didDeactivate audioSession: AVAudioSession) {
        print("Audio session deactivated")
        if let rtcAudioSession = NSClassFromString("RTCAudioSession") as? NSObject.Type {
            let shared = rtcAudioSession.perform(NSSelectorFromString("sharedInstance")).takeUnretainedValue() as! NSObject
            shared.perform(NSSelectorFromString("audioSessionDidDeactivate:"), with: audioSession)
            shared.setValue(false, forKey: "isAudioEnabled")
            print("Notified RTCAudioSession deactivated successfully")
        }
    }
}
