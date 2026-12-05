//
//  RecoveredWorkoutActionTests.swift
//  WatchOSTests
//
//  Tests for `RecoveredWorkoutAction`, which decides what happens to a workout
//  that watchOS kept running while the app was not (a crash, the system freeing
//  memory, an app update). Monitoring that was on must carry on: pausing it on
//  every relaunch silently stopped the reminders.
//

import HealthKit
import Testing
@testable import WatchOS

@Suite("RecoveredWorkoutAction")
struct RecoveredWorkoutActionTests {

    /// Monitoring was on and the workout still runs: carry on, do not pause.
    @Test func runningWorkoutContinuesWhenMonitoringWasOn() {
        #expect(RecoveredWorkoutAction(wantsMonitoring: true, hasOtherSession: false, sessionState: .running) == .continueMonitoring)
    }

    /// A workout the system paused is resumed rather than ended.
    @Test func pausedWorkoutContinuesWhenMonitoringWasOn() {
        #expect(RecoveredWorkoutAction(wantsMonitoring: true, hasOtherSession: false, sessionState: .paused) == .continueMonitoring)
    }

    /// Monitoring paused in Controls stays paused, so the heart rate sensor turns off (#131).
    @Test func workoutEndsWhenMonitoringWasPaused() {
        #expect(RecoveredWorkoutAction(wantsMonitoring: false, hasOtherSession: false, sessionState: .running) == .end)
    }

    /// A workout that can no longer run is ended; monitoring then starts a fresh one.
    @Test(arguments: [HKWorkoutSessionState.notStarted, .prepared, .stopped, .ended])
    func workoutThatCannotRunIsEnded(state: HKWorkoutSessionState) {
        #expect(RecoveredWorkoutAction(wantsMonitoring: true, hasOtherSession: false, sessionState: state) == .end)
    }

    /// Two workouts never run at once: a session started in the meantime wins.
    @Test func workoutEndsWhenAnotherSessionRuns() {
        #expect(RecoveredWorkoutAction(wantsMonitoring: true, hasOtherSession: true, sessionState: .running) == .end)
    }
}
