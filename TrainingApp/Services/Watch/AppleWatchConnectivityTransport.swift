import Foundation
#if canImport(WatchConnectivity)
import WatchConnectivity
#endif

@MainActor
final class AppleWatchConnectivityTransport: NSObject, WatchConnectivityTransportProtocol {
    var onCommandDataReceived: ((Data) -> Void)?

    private var pendingSnapshotData: Data?
    private var didActivate = false

    var isSupported: Bool {
        #if canImport(WatchConnectivity)
        WCSession.isSupported()
        #else
        false
        #endif
    }

    var isReachable: Bool {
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
        #endif
    }

    func publishSnapshotData(_ data: Data) {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else {
            pendingSnapshotData = data
            activate()
            return
        }

        pendingSnapshotData = nil
        let payload: [String: Any] = [WatchActiveWorkoutSnapshot.payloadKey: data]
        try? session.updateApplicationContext(payload)

        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
        }
        #endif
    }

    private func flushPendingSnapshotIfNeeded() {
        guard let data = pendingSnapshotData else { return }
        pendingSnapshotData = nil
        publishSnapshotData(data)
    }

    private func deliverCommandData(_ data: Data) {
        onCommandDataReceived?(data)
    }
}

#if canImport(WatchConnectivity)
extension AppleWatchConnectivityTransport: WCSessionDelegate {
    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: (any Error)?
    ) {
        guard activationState == .activated else { return }
        Task { @MainActor [weak self] in
            self?.flushPendingSnapshotIfNeeded()
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let data = message[WatchWorkoutCommand.payloadKey] as? Data else { return }
        Task { @MainActor [weak self] in
            self?.deliverCommandData(data)
        }
    }

    nonisolated func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        replyHandler([:])
        guard let data = message[WatchWorkoutCommand.payloadKey] as? Data else { return }
        Task { @MainActor [weak self] in
            self?.deliverCommandData(data)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let data = userInfo[WatchWorkoutCommand.payloadKey] as? Data else { return }
        Task { @MainActor [weak self] in
            self?.deliverCommandData(data)
        }
    }

    nonisolated func session(
        _ session: WCSession,
        didReceiveApplicationContext applicationContext: [String: Any]
    ) {
        guard let data = applicationContext[WatchWorkoutCommand.payloadKey] as? Data else { return }
        Task { @MainActor [weak self] in
            self?.deliverCommandData(data)
        }
    }
}
#endif
