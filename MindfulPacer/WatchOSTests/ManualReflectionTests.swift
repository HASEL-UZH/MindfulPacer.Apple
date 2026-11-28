//
//  ManualReflectionTests.swift
//  WatchOSTests
//
//  Tests for starting a reflection on the Watch without a reminder, from
//  Controls or from the Create Reflection complication (#8).
//

import Foundation
import Testing
@testable import WatchOS

@MainActor
@Suite("ManualReflection")
struct ManualReflectionTests {

    /// A reflection started on the Watch has no reminder.
    @Test func manualSelectionHasNoReminder() {
        let selection = ActivitySelectionInfo.manual()
        #expect(selection.isManual)
        #expect(selection.reminderID == nil)
    }

    /// A reflection a reminder asked for keeps its reminder.
    @Test func reminderSelectionIsNotManual() {
        let selection = ActivitySelectionInfo(id: UUID(), reminderID: UUID())
        #expect(!selection.isManual)
    }

    /// Starting a reflection opens the activity list.
    @Test func startOpensActivityList() {
        let navigation = NavigationManager()
        navigation.startManualReflection()
        #expect(navigation.pendingActivitySelection?.isManual == true)
    }

    /// An activity list that is already open, for example for a reminder, is not replaced.
    @Test func startKeepsOpenActivityList() {
        let navigation = NavigationManager()
        let reminderSelection = ActivitySelectionInfo(id: UUID(), reminderID: UUID())
        navigation.pendingActivitySelection = reminderSelection
        navigation.startManualReflection()
        #expect(navigation.pendingActivitySelection?.id == reminderSelection.id)
        #expect(navigation.pendingActivitySelection?.isManual == false)
    }

    /// Only the complication's URL starts a reflection.
    @Test func recognisesComplicationURL() {
        #expect(NavigationManager.isCreateReflectionURL(ComplicationKeys.createReflectionURL))
        #expect(!NavigationManager.isCreateReflectionURL(URL(string: "mindfulpacer://controls")!))
        #expect(!NavigationManager.isCreateReflectionURL(URL(string: "https://mindfulpacer.ch")!))
    }

    /// Without a reminder a reflection never counts as missed, even before an activity is chosen.
    @Test func reflectionWithoutReminderIsNotMissed() {
        let manual = Reflection(wellBeing: nil, fatigue: nil, shortnessOfBreath: nil, sleepDisorder: nil,
                                cognitiveImpairment: nil, physicalPain: nil, depressionOrAnxiety: nil)
        #expect(!manual.isMissedReflection)

        let fromReminder = Reflection(wellBeing: nil, fatigue: nil, shortnessOfBreath: nil, sleepDisorder: nil,
                                      cognitiveImpairment: nil, physicalPain: nil, depressionOrAnxiety: nil,
                                      reminderType: .medium)
        #expect(fromReminder.isMissedReflection)
    }
}
