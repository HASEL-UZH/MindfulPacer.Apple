//
//  SystemDelegate.swift
//  WatchOS
//
//  Created by Grigor Dochev on 10.08.2025.
//

import Foundation
import UserNotifications
import WatchConnectivity
import WatchKit
import SwiftData

class SystemDelegate: NSObject, @preconcurrency UNUserNotificationCenterDelegate, WCSessionDelegate, @unchecked Sendable {
    
    private let alertCacheKey = "com.mindfulpacer.alertDataCache"
    private let triggerDataLifetime: TimeInterval = 7 * 24 * 60 * 60
    
    private var modelContext: ModelContext?
    
    private var triggerDataDirectory: URL {
        URL.applicationSupportDirectory.appending(path: "TriggerData", directoryHint: .isDirectory)
    }
    
    @MainActor
    func configure() {
        guard self.modelContext == nil else { return }
        
        removeStaleTriggerData()
        
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        self.modelContext = ModelContainer.prod.mainContext
    }
    
    override init() {
        super.init()
    }
    
    @MainActor
    func cacheTriggerData(_ data: [MeasurementSample], for alertID: UUID) {
        do {
            try FileManager.default.createDirectory(at: triggerDataDirectory, withIntermediateDirectories: true)
            let encodedData = try JSONEncoder().encode(data)
            try encodedData.write(to: triggerDataFile(for: alertID), options: .atomic)
        } catch {
            print("DEBUGY: ERROR - Failed to encode and cache trigger data: \(error)")
        }
    }
    
    func retrieveTriggerData(for alertID: UUID) -> [MeasurementSample]? {
        let fileURL = triggerDataFile(for: alertID)
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        defer { try? FileManager.default.removeItem(at: fileURL) }
        
        return try? JSONDecoder().decode([MeasurementSample].self, from: data)
    }
    
    /// Drops the old shared UserDefaults value, since watchOS aborts the app when one UserDefaults write is over 1 MB, and samples of alerts left unanswered for 7 days.
    func removeStaleTriggerData() {
        UserDefaults.standard.removeObject(forKey: alertCacheKey)
        
        let fileManager = FileManager.default
        guard let files = try? fileManager.contentsOfDirectory(
            at: triggerDataDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey]
        ) else { return }
        
        for file in files {
            let modified = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
            if Date.now.timeIntervalSince(modified) > triggerDataLifetime {
                try? fileManager.removeItem(at: file)
            }
        }
    }
    
    private func triggerDataFile(for alertID: UUID) -> URL {
        triggerDataDirectory.appending(path: alertID.uuidString)
    }
    
    @MainActor
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if response.notification.request.identifier == MonitoringWatchdog.identifier {
            MonitoringLog.add("Opened from the Monitoring Stopped notification")
        }

        let userInfo = response.notification.request.content.userInfo
        
        guard let alertIDString = userInfo["alert_id"] as? String,
              let alertID = UUID(uuidString: alertIDString),
              let reminderIDString = userInfo["reminder_id"] as? String,
              let reminderID = UUID(uuidString: reminderIDString) else {
            completionHandler()
            return
        }
        
        if let modelContext,
           let reminder = fetchReminder(by: reminderID, from: modelContext),
           reminder.measurementType == .steps,
           reminder.interval == .oneDay {
            StepDayMuteStore.muteForToday()
        }
        
        switch response.actionIdentifier {
        case "ACCEPT_ADD_DETAILS_ACTION":
            Services.shared.navigationManager.pendingActivitySelection = ActivitySelectionInfo(
                id: alertID,
                reminderID: reminderID
            )
            
        case "ACCEPT_LATER_ACTION":
            _ = createReflectionFromNotification(reminderID: reminderID, alertID: alertID)
            
        default:
            break
        }
        
        completionHandler()
    }
    
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        print("DEBUGY: Notification arrived while app is in foreground. Suppressing system UI.")
        completionHandler([])
    }
    
    @MainActor
    func createAndSendReflection(reminderID: UUID, alertID: UUID, activity: Activity?, subactivity: Subactivity?) {
        guard let modelContext else { return }
        guard let reminder = fetchReminder(by: reminderID, from: modelContext) else {
            print("DEBUGY: Could not find reminder with ID \(reminderID).")
            return
        }
        
        let triggerSamples = self.retrieveTriggerData(for: alertID) ?? []
        
        let reflection = Reflection(
            date: Date(),
            activity: activity,
            subactivity: subactivity,
            mood: nil,
            didTriggerCrash: false,
            wellBeing: nil,
            fatigue: nil,
            shortnessOfBreath: nil,
            sleepDisorder: nil,
            cognitiveImpairment: nil,
            physicalPain: nil,
            depressionOrAnxiety: nil,
            additionalInformation: "",
            measurementType: reminder.measurementType,
            reminderType: reminder.reminderType,
            threshold: reminder.threshold,
            interval: reminder.interval,
            triggerSamples: triggerSamples,
            isRejected: false
        )
        
        modelContext.insert(reflection)
        
        do {
            try modelContext.save()
            BackgroundReflectionsStore.shared.upsert(.init(from: reflection))
            sendEditReflectionRequestToPhone(
                reflectionID: reflection.id,
                activityID: activity?.id,
                subactivityID: subactivity?.id
            )
        } catch {
            print("DEBUGY: Failed to save reflection: \(error.localizedDescription)")
        }
    }
    
    /// Saves the choice from the activity list: for the reminder that asked, or as a new reflection.
    @MainActor
    func saveReflection(for selection: ActivitySelectionInfo, activity: Activity?, subactivity: Subactivity?) {
        if let reminderID = selection.reminderID {
            createAndSendReflection(reminderID: reminderID, alertID: selection.id, activity: activity, subactivity: subactivity)
        } else if let activity {
            createAndSendManualReflection(activity: activity, subactivity: subactivity)
        }
    }

    /// Saves a reflection started on the Watch at the current time. It has no reminder, so it never counts as missed.
    @MainActor
    func createAndSendManualReflection(activity: Activity, subactivity: Subactivity?) {
        guard let modelContext else { return }

        let reflection = Reflection(
            activity: activity,
            subactivity: subactivity,
            wellBeing: nil,
            fatigue: nil,
            shortnessOfBreath: nil,
            sleepDisorder: nil,
            cognitiveImpairment: nil,
            physicalPain: nil,
            depressionOrAnxiety: nil
        )

        modelContext.insert(reflection)

        do {
            try modelContext.save()
            BackgroundReflectionsStore.shared.upsert(.init(from: reflection))
            WKInterfaceDevice.current().play(.success)
            sendEditReflectionRequestToPhone(
                reflectionID: reflection.id,
                activityID: activity.id,
                subactivityID: subactivity?.id
            )
        } catch {
            print("DEBUGY: Failed to save reflection: \(error.localizedDescription)")
        }
    }
    
    @MainActor
    private func createReflectionFromNotification(reminderID: UUID, alertID: UUID) -> Reflection? {
        guard let modelContext else { return nil }
        guard let reminder = fetchReminder(by: reminderID, from: modelContext) else { return nil }
        
        let triggerSamples = self.retrieveTriggerData(for: alertID) ?? []
        
        let reflection = Reflection(
            date: Date(),
            activity: nil,
            subactivity: nil,
            mood: nil,
            didTriggerCrash: false,
            wellBeing: nil,
            fatigue: nil,
            shortnessOfBreath: nil,
            sleepDisorder: nil,
            cognitiveImpairment: nil,
            physicalPain: nil,
            depressionOrAnxiety: nil,
            additionalInformation: "",
            measurementType: reminder.measurementType,
            reminderType: reminder.reminderType,
            threshold: reminder.threshold,
            interval: reminder.interval,
            triggerSamples: triggerSamples,
            isRejected: false
        )
        
        modelContext.insert(reflection)
        
        do {
            try modelContext.save()
            BackgroundReflectionsStore.shared.upsert(.init(from: reflection))
            return reflection
        } catch {
            print("DEBUGY: Failed to save reflection: \(error.localizedDescription)")
            return nil
        }
    }
    
    private func fetchReminder(by id: UUID, from context: ModelContext) -> Reminder? {
        let descriptor = FetchDescriptor<Reminder>(predicate: #Predicate { $0.id == id })
        return try? context.fetch(descriptor).first
    }
    
    func sendEditReflectionRequestToPhone(reflectionID: UUID, activityID: UUID?, subactivityID: UUID?) {
        guard WCSession.default.isReachable else { return }
        
        var message: [String: Any] = [
            MessageKeys.command: MessageCommand.openReflectionForEditing.rawValue,
            "reflection_id": reflectionID.uuidString
        ]
        
        if let activityID = activityID {
            message["activity_id"] = activityID.uuidString
        }
        if let subactivityID = subactivityID {
            message["subactivity_id"] = subactivityID.uuidString
        }
        
        WCSession.default.sendMessage(message, replyHandler: nil) { error in
            print("Error sending edit reflection request: \(error.localizedDescription)")
            
        }
    }
    
    func requestCreateReflectionOnPhone() {
        print("DEBUGY WATCH: SystemDelegate's request method called.")
        
        guard WCSession.default.isReachable else {
            print("DEBUGY WATCH: ERROR - iPhone is not reachable. Message will NOT be sent.")
            return
        }
        
        print("DEBUGY WATCH: iPhone is reachable. Sending message...")
        let message: [String: Any] = [MessageKeys.command: MessageCommand.requestCreateReflection.rawValue]
        
        WCSession.default.sendMessage(message, replyHandler: nil) { error in
            print("DEBUGY WATCH: ERROR - sendMessage failed with error: \(error.localizedDescription)")
        }
    }
    
    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        if let error = error {
            print("SystemDelegate: WCSession activation failed: \(error.localizedDescription)")
        } else {
            print("SystemDelegate: WCSession activated with state: \(activationState.rawValue)")
            Task { @MainActor in MonitoringLog.sendToPhone() }
        }
    }
    
    func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String : Any]) -> Void
    ) {
        if let command = message[MessageKeys.command] as? String,
           let messageCommand = MessageCommand(rawValue: command) {
            
            switch messageCommand {
            case .remindersUpdated:
                Task { @MainActor in
                    Services.shared.monitorService.remindersChangedOnPhone()
                }
            case .ping:
                replyHandler(["ack": "pong"])
            default:
                break
            }
        }
    }
    
    private func sendReflectionRequestToPhone(with data: [(value: Double, date: Date)]) {
        guard WCSession.default.isReachable else {
            print("iPhone is not reachable to create reflection.")
            return
        }
        
        let serializableData = data.map { ["value": $0.value, "timestamp": $0.date.timeIntervalSince1970] }
        
        let message: [String: Any] = [
            MessageKeys.command: MessageCommand.createReflection.rawValue,
            MessageKeys.data: serializableData
        ]
        
        WCSession.default.sendMessage(message, replyHandler: nil) { error in
            print("Error sending reflection request to phone: \(error.localizedDescription)")
            
        }
    }
}
