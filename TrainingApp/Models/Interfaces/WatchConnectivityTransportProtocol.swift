import Foundation

@MainActor
protocol WatchConnectivityTransportProtocol: AnyObject {
    var isSupported: Bool { get }
    var isReachable: Bool { get }
    var onCommandDataReceived: ((Data) -> Void)? { get set }

    func activate()
    func publishSnapshotData(_ data: Data)
}
