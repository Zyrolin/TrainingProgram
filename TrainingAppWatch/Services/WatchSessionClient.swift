import Foundation
#if canImport(WatchConnectivity)
import WatchConnectivity
#endif

@MainActor
final class WatchSessionClient: NSObject {
    var onSnapshotDataReceived: ((Data) -> Void)?
    var onReachabilityChanged: ((Bool) -> Void)?

    private var didActivate = false

    var isPhoneReachable: Bool {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported() else { return false }
        return WCSession.default.isReachable
        #else
        return false
        #endif
    }

    func activate() {
        #if canImport(WatchConnectivity)
        guard !didActivate, WCSession.isSupported() else { return }
        didActivate = true
        let session = WCSession.default
        session.delegate = self
        session.activate()

        if let cachedData = session.receivedApplicationContext[WatchActiveWorkoutSnapshot.payloadKey] as? Data {
            onSnapshotDataReceived?(cachedData)
        }
        #endif
    }

    func sendCommand(_ command: WatchWorkoutCommand) {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported(),
              let data = try? JSONEncoder().encode(command) else {
            return
        }
        let session = WCSession.default
        guard session.activationState == .activated else {
            activate()
            return
        }

        let payload: [String: Any] = [WatchWorkoutCommand.payloadKey: data]
        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil) { _ in
                if command.kind != .requestSnapshot {
                    session.transferUserInfo(payload)
                }
            }
        } else if command.kind != .requestSnapshot {
            session.transferUserInfo(payload)
        }
        #endif
    }

    private func handleActivatedSession() {
        #if canImport(WatchConnectivity)
        let session = WCSession.default
        onReachabilityChanged?(session.isReachable)
        if let cachedData = session.receivedApplicationContext[WatchActiveWorkoutSnapshot.payloadKey] as? Data {
            onSnapshotDataReceived?(cachedData)
        }
        sendCommand(.requestSnapshot())
        #endif
    }
}

#if canImport(WatchConnectivity)
extension WatchSessionClient: WCSessionDelegate {
    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: (any Error)?
    ) {
        guard activationState == .activated else { return }
        Task { @MainActor [weak self] in
            self?.handleActivatedSession()
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor [weak self] in
            self?.onReachabilityChanged?(reachable)
            if reachable {
                self?.sendCommand(.requestSnapshot())
            }
        }
    }

    nonisolated func session(
        _ session: WCSession,
        didReceiveApplicationContext applicationContext: [String: Any]
    ) {
        guard let data = applicationContext[WatchActiveWorkoutSnapshot.payloadKey] as? Data else { return }
        Task { @MainActor [weak self] in
            self?.onSnapshotDataReceived?(data)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let data = message[WatchActiveWorkoutSnapshot.payloadKey] as? Data else { return }
        Task { @MainActor [weak self] in
            self?.onSnapshotDataReceived?(data)
        }
    }
}
#endif
