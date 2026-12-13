import Testing
import Foundation
@testable import WatchOS

@MainActor
@Suite("Watch chart presentation")
struct WatchChartPresentationTests {
    @Test func heartRateHistoryRemainsVisibleWhenPaused() {
        let model = HomeViewModel.mock
        model.togglePauseResume()
        #expect(model.isManuallyPaused)
        #expect(model.hasHeartRateData)
        #expect(model.statusMessage == .paused)
    }

    @Test func heartRateScaleStartsTenBelowLowestSample() {
        let model = HomeViewModel.mock
        model.heartRateSamples = [(82, .now.addingTimeInterval(-60)), (88, .now)]
        #expect(model.heartRateChartYDomain.lowerBound == 72)
        #expect(model.heartRateChartYDomain.upperBound >= 110)
    }

    @Test func stepsUseZeroBaselineWithoutUnrelatedRollingThresholds() {
        let model = HomeViewModel.mock
        model.hourlyStepData = [(.now, 100)]
        #expect(model.stepsChartYDomain.lowerBound == 0)
        #expect(model.stepsChartYDomain.upperBound < 120)
    }

    @Test func singleReadingStillHasFullHourDomain() {
        let model = HomeViewModel.mock
        model.heartRateSamples = [(85, .now)]
        #expect(model.hasHeartRateData)
        #expect(model.heartRateChartDateRange.upperBound.timeIntervalSince(model.heartRateChartDateRange.lowerBound) == 3600)
    }

    @Test func quietHourDrawsFlatLineOnlyWhileMonitoring() {
        let model = HomeViewModel.mock
        model.hourlyStepData = [(.now.addingTimeInterval(-3600), 0), (.now, 0)]
        #expect(model.hasStepsData)
        model.togglePauseResume()
        #expect(!model.hasStepsData)
        #expect(model.emptyState(for: .steps).symbol == "pause.circle.fill")
    }

    @Test func pausedHourWithStepsStillShowsChart() {
        let model = HomeViewModel.mock
        model.togglePauseResume()
        model.hourlyStepData = [(.now.addingTimeInterval(-3600), 0), (.now, 24)]
        #expect(model.hasStepsData)
    }

    @Test func cumulativeStepsStartAtZeroAndStayFlatThroughEmptyBlocks() {
        let start = Date(timeIntervalSince1970: 1_790_687_400)
        let now = start.addingTimeInterval(3600)
        let blocks: [(end: Date, steps: Double?)] = [
            (start.addingTimeInterval(300), nil),
            (start.addingTimeInterval(600), nil),
            (start.addingTimeInterval(900), 24),
            (start.addingTimeInterval(1200), nil),
            (now.addingTimeInterval(120), 6)
        ]
        let series = HealthMonitorService.cumulativeSteps(from: blocks, start: start, now: now)
        #expect(series.map(\.steps) == [0, 0, 0, 24, 24, 30])
        #expect(series.first?.date == start)
        #expect(series.last?.date == now)
    }

    @Test func cumulativeStepsReachNowWhenNoBlocksAreReturned() {
        let start = Date(timeIntervalSince1970: 1_790_687_400)
        let now = start.addingTimeInterval(3600)
        let series = HealthMonitorService.cumulativeSteps(from: [], start: start, now: now)
        #expect(series.map(\.steps) == [0, 0])
        #expect(series.map(\.date) == [start, now])
    }

    @Test func emptyAndPausedStatesAreDistinct() {
        let model = HomeViewModel.mock
        model.hourlyStepData = []
        #expect(!model.hasStepsData)
        #expect(model.emptyState(for: .steps).symbol == "figure.walk")
        model.togglePauseResume()
        #expect(model.emptyState(for: .steps).symbol == "pause.circle.fill")
    }
}
