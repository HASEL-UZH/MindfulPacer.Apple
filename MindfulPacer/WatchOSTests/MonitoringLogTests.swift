//
//  MonitoringLogTests.swift
//  WatchOSTests
//
//  Tests for `MonitoringLog`, the history of workout starts, ends, failures and
//  recoveries that the Watch sends to the iPhone for the System Report. It must
//  stay small: only the newest entries are kept.
//

import HealthKit
import Testing
@testable import WatchOS

@MainActor
@Suite("MonitoringLog", .serialized)
struct MonitoringLogTests {

    /// Only the newest 300 entries are kept, oldest first.
    @Test func keepsTheNewestEntries() {
        MonitoringLog.removeAll()
        defer { MonitoringLog.removeAll() }

        for index in 1...310 {
            MonitoringLog.add("event \(index)")
        }

        let entries = MonitoringLog.entries
        #expect(entries.count == 300)
        #expect(entries.first?.hasSuffix("  event 11") == true)
        #expect(entries.last?.hasSuffix("  event 310") == true)
    }

    /// Each entry starts with the time, so a stop can be matched with what the tester remembers.
    @Test func entriesStartWithTheTime() throws {
        MonitoringLog.removeAll()
        defer { MonitoringLog.removeAll() }

        MonitoringLog.add("Workout running")

        let entry = try #require(MonitoringLog.entries.last)
        #expect(entry.range(of: #"^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}  Workout running$"#, options: .regularExpression) != nil)
    }

    /// Workout states read as words in the log.
    @Test func workoutStatesHaveReadableNames() {
        #expect(HKWorkoutSessionState.running.logName == "running")
        #expect(HKWorkoutSessionState.paused.logName == "paused")
        #expect(HKWorkoutSessionState.stopped.logName == "stopped")
        #expect(HKWorkoutSessionState.ended.logName == "ended")
    }
}
