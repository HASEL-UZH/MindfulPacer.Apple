//
//  TriggerDataCacheTests.swift
//  WatchOSTests
//
//  Tests for the samples `SystemDelegate` keeps for each alert until the alert
//  is answered. They used to go into one UserDefaults value that only grew,
//  and watchOS aborts the app when one UserDefaults write is over 1 MB, so
//  each alert now has its own file.
//

import Foundation
import Testing
@testable import WatchOS

@MainActor
@Suite("TriggerDataCache", .serialized)
struct TriggerDataCacheTests {

    private let delegate = SystemDelegate()

    private let samples = [
        MeasurementSample(type: .heartRate, value: 121, date: Date(timeIntervalSince1970: 1_765_000_000)),
        MeasurementSample(type: .heartRate, value: 134.5, date: Date(timeIntervalSince1970: 1_765_000_005))
    ]

    private func file(for alertID: UUID) -> URL {
        URL.applicationSupportDirectory
            .appending(path: "TriggerData", directoryHint: .isDirectory)
            .appending(path: alertID.uuidString)
    }

    /// Samples read back are the ones that were cached, and reading removes the file.
    @Test func readsBackCachedSamplesOnce() {
        let alertID = UUID()
        defer { try? FileManager.default.removeItem(at: file(for: alertID)) }

        delegate.cacheTriggerData(samples, for: alertID)
        #expect(FileManager.default.fileExists(atPath: file(for: alertID).path(percentEncoded: false)))

        #expect(delegate.retrieveTriggerData(for: alertID) == samples)
        #expect(!FileManager.default.fileExists(atPath: file(for: alertID).path(percentEncoded: false)))
        #expect(delegate.retrieveTriggerData(for: alertID) == nil)
    }

    /// An alert with no cached samples gives nil.
    @Test func unknownAlertGivesNil() {
        #expect(delegate.retrieveTriggerData(for: UUID()) == nil)
    }

    /// The old shared UserDefaults value is removed at launch.
    @Test func cleanupRemovesTheOldUserDefaultsValue() {
        defer { UserDefaults.standard.removeObject(forKey: StorageKeys.alertCacheKey) }
        UserDefaults.standard.set(Data(repeating: 1, count: 64), forKey: StorageKeys.alertCacheKey)

        delegate.removeStaleTriggerData()

        #expect(UserDefaults.standard.object(forKey: StorageKeys.alertCacheKey) == nil)
    }

    /// Samples of alerts left unanswered for more than 7 days are removed, newer ones stay.
    @Test func cleanupRemovesSamplesOlderThanSevenDays() throws {
        let oldAlertID = UUID()
        let newAlertID = UUID()
        defer {
            try? FileManager.default.removeItem(at: file(for: oldAlertID))
            try? FileManager.default.removeItem(at: file(for: newAlertID))
        }

        delegate.cacheTriggerData(samples, for: oldAlertID)
        delegate.cacheTriggerData(samples, for: newAlertID)
        try FileManager.default.setAttributes(
            [.modificationDate: Date.now.addingTimeInterval(-8 * 24 * 60 * 60)],
            ofItemAtPath: file(for: oldAlertID).path(percentEncoded: false)
        )

        delegate.removeStaleTriggerData()

        #expect(delegate.retrieveTriggerData(for: oldAlertID) == nil)
        #expect(delegate.retrieveTriggerData(for: newAlertID) == samples)
    }
}
