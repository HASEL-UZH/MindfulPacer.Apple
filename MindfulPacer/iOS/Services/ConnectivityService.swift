//
//  ConnectivityService.swift
//  iOS
//
//  Created by Grigor Dochev on 06.07.2024.
//

import SwiftUI
import Combine
import Foundation
import WatchConnectivity

// MARK: - WatchConnectionStatus

enum WatchConnectionStatus: String {
    case initializing = "Initializing"
    case noWatchPaired = "No Watch Paired"
    case appNotInstalled = "App Not Installed"
    case disconnected = "Disconnected"
    case connected = "Active & Steady"

    var description: String {
        switch self {
        case .initializing:
            String(localized: "Initializing")
        case .noWatchPaired:
            String(localized: "No Watch Paired")
        case .appNotInstalled:
            String(localized: "App Not Installed")
        case .disconnected:
            String(localized: "Disconnected")
        case .connected:
            String(localized: "Active & Steady")
        }
    }

    var symbolName: String {
        switch self {
        case .initializing:
            return "applewatch.radiowaves.left.and.right"
        case .noWatchPaired:
            return "applewatch.slash"
        case .appNotInstalled:
            return "exclamationmark.applewatch"
        case .disconnected:
            return "applewatch.slash"
        case .connected:
            return "checkmark.applewatch"
        }
    }

    var color: Color {
        switch self {
        case .initializing:
            return .cyan
        case .noWatchPaired, .appNotInstalled, .disconnected:
            return .red
        case .connected:
            return .green
        }
    }
}

// MARK: - WatchConnectionSpeed

enum WatchConnectionSpeed: String {
    case checking = "Checking"
    case noResponse = "No Response"
    case fast = "Fast"
    case normal = "Normal"
    case slow = "Slow"

    var description: String {
        switch self {
        case .checking:
            String(localized: "Checking")
        case .noResponse:
            String(localized: "No Response")
        case .fast:
            String(localized: "Fast")
        case .normal:
            String(localized: "Normal")
        case .slow:
            String(localized: "Slow")
        }
    }

    var symbolName: String {
        switch self {
        case .checking:
            return "wifi.exclamationmark"
        case .noResponse:
            return "wifi.slash"
        case .fast:
            return "bolt.fill"
        case .normal:
            return "wifi"
        case .slow:
            return "tortoise.fill"
        }
    }

    var color: Color {
        switch self {
        case .fast: return .green
        case .normal: return .yellow
        case .slow: return .orange
        case .noResponse: return .red
        default: return .secondary
        }
    }
}

// MARK: - WatchEventCoordinator

@MainActor
class WatchEventCoordinator {
    static let shared = WatchEventCoordinator()
    let createReflectionSubject = PassthroughSubject<[(value: Double, date: Date)], Never>()
    let requestCreateReflectionSheetSubject = PassthroughSubject<Void, Never>()
    let openReflectionSubject = PassthroughSubject<(reflectionID: UUID, activityID: UUID?, subactivityID: UUID?), Never>()
    private init() {}
}

// MARK: - WatchMonitoringLog

/// The monitoring log the Watch app sends with its application context: workout starts, ends,
/// failures and recoveries with their times. The System Report mail in Settings includes it.
enum WatchMonitoringLog {
    static let applicationContextKey = "watchMonitoringLog"
    private static let linesKey = "watchMonitoringLog.lines"
    private static let receivedAtKey = "watchMonitoringLog.receivedAt"

    static func store(from applicationContext: [String: Any]) {
        guard let lines = applicationContext[applicationContextKey] as? [String] else { return }
        DefaultsStore.shared.set(lines, forKey: linesKey)
        DefaultsStore.shared.set(Date(), forKey: receivedAtKey)
    }

    static var lines: [String] {
        DefaultsStore.shared.stringArray(forKey: linesKey) ?? []
    }

    static var receivedAt: Date? {
        DefaultsStore.shared.object(forKey: receivedAtKey) as? Date
    }
}

// MARK: - ConnectivityServiceProtocol

protocol ConnectivityServiceProtocol: Sendable {
    func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String : Any]) -> Void)
    func session(_ session: WCSession, didReceiveMessage message: [String: Any])
}

// MARK: - ConnectivityService

final class ConnectivityService: NSObject, ConnectivityServiceProtocol, WCSessionDelegate, ObservableObject, @unchecked Sendable {

    static let shared = ConnectivityService()

    @Published private var isPaired: Bool = false
    @Published private var isWatchAppInstalled: Bool = false
    @Published private var isReachable: Bool = false
    @Published private var lastLatency: TimeInterval?

    @Published private(set) var connectionStatus: WatchConnectionStatus = .initializing
    @Published private(set) var connectionSpeed: WatchConnectionSpeed = .noResponse

    private let session = WCSession.default
    private var pingTimer: Timer?
    private var cancellables = Set<AnyCancellable>()

    private override init() {
        super.init()
        if WCSession.isSupported() {
            session.delegate = self
            session.activate()
        }
        subscribeToStateChanges()
    }

    private func subscribeToStateChanges() {
        Publishers.CombineLatest4($isPaired, $isWatchAppInstalled, $isReachable, $lastLatency)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateConnectionStateEnums()
            }
            .store(in: &cancellables)
    }

    private func updateConnectionStateEnums() {
        if !isPaired {
            connectionStatus = .noWatchPaired
            connectionSpeed = .noResponse
            return
        }

        if !isWatchAppInstalled {
            connectionStatus = .appNotInstalled
            connectionSpeed = .noResponse
            return
        }

        connectionStatus = .connected

        if !isReachable {
            connectionSpeed = .noResponse
        } else if let latency = lastLatency {
            let latencyMs = latency * 1000
            switch latencyMs {
            case 0..<100: connectionSpeed = .fast
            case 100..<500: connectionSpeed = .normal
            default: connectionSpeed = .slow
            }
        } else {
            connectionSpeed = .checking
        }
    }

    func startPinging() {
        guard pingTimer == nil else { return }
        sendPing()
        pingTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.sendPing()
        }
    }

    func stopPinging() {
        pingTimer?.invalidate()
        pingTimer = nil
        Task { @MainActor in
            self.lastLatency = nil
        }
    }

    private func sendPing() {
        guard session.isReachable else { return }
        let startTime = Date()
        session.sendMessage([MessageKeys.command: MessageCommand.ping.rawValue], replyHandler: { [weak self] _ in
            guard let self else { return }
            let latency = Date().timeIntervalSince(startTime)
            Task { @MainActor in
                self.lastLatency = latency
            }
        }, errorHandler: { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.lastLatency = nil
            }
        })
    }

    // MARK: - WCSessionDelegate Methods

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        WatchMonitoringLog.store(from: session.receivedApplicationContext)
        let paired = session.isPaired
        let installed = session.isWatchAppInstalled
        let reachable = session.isReachable
        Task { @MainActor in
            self.isPaired = paired
            self.isWatchAppInstalled = installed
            self.isReachable = reachable
        }
    }

    func sessionWatchStateDidChange(_ session: WCSession) {
        let paired = session.isPaired
        let installed = session.isWatchAppInstalled
        Task { @MainActor in
            self.isPaired = paired
            self.isWatchAppInstalled = installed
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor in
            self.isReachable = reachable
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String : Any]) {
        WatchMonitoringLog.store(from: applicationContext)
    }

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func session(_ session: WCSession, didReceiveMessage message: [String : Any], replyHandler: @escaping ([String : Any]) -> Void) {
        guard let commandString = message[MessageKeys.command] as? String,
              let command = MessageCommand(rawValue: commandString) else {
            replyHandler([:])
            return
        }

        switch command {
        case .ping:
            replyHandler(["ack": "pong"])
        default:
            replyHandler([:])
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String : Any]) {
        guard let commandString = message[MessageKeys.command] as? String,
              let command = MessageCommand(rawValue: commandString) else {
            return
        }

        switch command {
        case .openReflectionForEditing:
            guard let idString = message["reflection_id"] as? String,
                  let reflectionID = UUID(uuidString: idString) else { return }
            let activityID = (message["activity_id"] as? String).flatMap(UUID.init)
            let subactivityID = (message["subactivity_id"] as? String).flatMap(UUID.init)
            Task { @MainActor in
                WatchEventCoordinator.shared.openReflectionSubject.send(
                    (reflectionID: reflectionID, activityID: activityID, subactivityID: subactivityID)
                )
            }
        case .requestCreateReflection:
            Task { @MainActor in
                WatchEventCoordinator.shared.requestCreateReflectionSheetSubject.send()
            }
        default:
            break
        }
    }
}
