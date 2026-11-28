import XCTest
@testable import NightCryRescue

@MainActor
final class RescueStoreTests: XCTestCase {
    private func makeStore() -> (RescueStore, UserDefaults) {
        let name = "ncr.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        return (RescueStore(defaults: defaults), defaults)
    }

    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    func testStartsFromDefaultFlow() {
        let (store, _) = makeStore()
        XCTAssertEqual(store.steps.map(\.title), DefaultFlow.titles)
        XCTAssertNil(store.current)
        XCTAssertEqual(store.doneCount, 0)
        XCTAssertEqual(store.totalCount, 6)
        XCTAssertFalse(store.canUndoReset)
    }

    func testFirstTapStartsSession() {
        let (store, _) = makeStore()
        let step = store.steps[0]
        store.toggle(step, at: base)

        XCTAssertNotNil(store.current)
        XCTAssertEqual(store.current?.startedAt, base)
        XCTAssertEqual(store.checkedAt(step), base)
        XCTAssertEqual(store.doneCount, 1)
    }

    func testTapAgainRemovesTheCheck() {
        let (store, _) = makeStore()
        let step = store.steps[0]
        store.toggle(step, at: base)
        store.toggle(step, at: base.addingTimeInterval(60))

        XCTAssertEqual(store.checkedAt(step), nil)
        XCTAssertEqual(store.doneCount, 0)
    }

    func testResetArchivesAndCanBeUndone() {
        let (store, _) = makeStore()
        let step = store.steps[0]
        store.toggle(step, at: base)
        store.toggle(store.steps[1], at: base.addingTimeInterval(120))

        store.reset(at: base.addingTimeInterval(600))
        XCTAssertNil(store.current)
        XCTAssertEqual(store.past.count, 1)
        XCTAssertEqual(store.past[0].endedAt, base.addingTimeInterval(600))
        XCTAssertTrue(store.canUndoReset)
        XCTAssertEqual(store.doneCount, 0)

        XCTAssertTrue(store.undoReset())
        XCTAssertNotNil(store.current)
        XCTAssertEqual(store.doneCount, 2)
        XCTAssertFalse(store.canUndoReset)
    }

    func testPreviousTimeComesFromTheLastRound() {
        let (store, _) = makeStore()
        let diaper = store.steps[0]
        XCTAssertNil(store.previousAt(diaper))

        store.toggle(diaper, at: base)
        store.reset(at: base.addingTimeInterval(300))

        XCTAssertEqual(store.previousAt(diaper), base)
        store.toggle(store.steps[1], at: base.addingTimeInterval(400))
        XCTAssertEqual(store.previousAt(diaper), base)
    }

    func testStaleSessionIsClosed() {
        let (store, _) = makeStore()
        store.toggle(store.steps[0], at: base)

        XCTAssertTrue(store.closeStaleSession(now: base.addingTimeInterval(RescueStore.staleAfter + 60)))
        XCTAssertNil(store.current)
        XCTAssertEqual(store.past.count, 1)
        XCTAssertEqual(store.past[0].endedAt, base)
    }

    func testRecentSessionStaysOpen() {
        let (store, _) = makeStore()
        store.toggle(store.steps[0], at: base)

        XCTAssertFalse(store.closeStaleSession(now: base.addingTimeInterval(60 * 60)))
        XCTAssertNotNil(store.current)
    }

    func testAddingCustomStepNeedsPro() {
        let (store, _) = makeStore()
        XCTAssertEqual(store.addCustomStep("寝かしつけ", isPro: false), .needsPro)
        XCTAssertEqual(store.steps.count, DefaultFlow.steps.count)
    }

    func testAddingCustomStep() {
        let (store, _) = makeStore()
        XCTAssertEqual(store.addCustomStep("  寝かしつけ  ", isPro: true), .done)
        XCTAssertEqual(store.steps.count, DefaultFlow.steps.count + 1)
        XCTAssertEqual(store.steps.last?.title, "寝かしつけ")
        XCTAssertEqual(store.steps.last?.isCustom, true)
        XCTAssertEqual(store.customStepCount, 1)
    }

    func testCustomStepLimit() {
        let (store, _) = makeStore()
        for index in 0..<FlowRules.maxCustomSteps {
            XCTAssertEqual(store.addCustomStep("追加\(index)", isPro: true), .done)
        }
        XCTAssertEqual(store.addCustomStep("もう一つ", isPro: true), .limitReached)
        XCTAssertEqual(store.customStepCount, FlowRules.maxCustomSteps)
    }

    func testEmptyTitleIsRejected() {
        let (store, _) = makeStore()
        XCTAssertEqual(store.addCustomStep("   ", isPro: true), .invalidTitle)
        XCTAssertEqual(store.steps.count, DefaultFlow.steps.count)
    }

    func testDefaultStepCannotBeRemoved() {
        let (store, _) = makeStore()
        XCTAssertEqual(store.removeStep(id: DefaultFlow.diaper, isPro: true), .notAllowed)
        XCTAssertEqual(store.steps.count, DefaultFlow.steps.count)
    }

    func testCustomStepCanBeRemoved() {
        let (store, _) = makeStore()
        store.addCustomStep("寝かしつけ", isPro: true)
        guard let custom = store.steps.last else {
            return XCTFail("追加した項目がありません")
        }
        XCTAssertEqual(store.removeStep(id: custom.id, isPro: true), .done)
        XCTAssertEqual(store.steps.count, DefaultFlow.steps.count)
    }

    func testReorderingNeedsPro() {
        let (store, _) = makeStore()
        let before = store.steps.map(\.title)
        XCTAssertEqual(store.moveSteps(from: IndexSet(integer: 0), to: 6, isPro: false), .needsPro)
        XCTAssertEqual(store.steps.map(\.title), before)
    }

    func testReorderingWorks() {
        let (store, _) = makeStore()
        XCTAssertEqual(store.moveSteps(from: IndexSet(integer: 0), to: 6, isPro: true), .done)
        XCTAssertEqual(store.steps.last?.title, "おむつ")
        XCTAssertEqual(store.steps.first?.title, "ミルク・授乳")
    }

    func testSettingsAreSaved() {
        let (store, _) = makeStore()
        store.setPartnerName("みか")
        store.setDefaultTimer(60)
        store.setLastSound(.heartbeat)

        XCTAssertEqual(store.settings.partnerName, "みか")
        XCTAssertEqual(store.settings.defaultTimerMinutes, 60)
        XCTAssertEqual(store.settings.lastSoundID, .heartbeat)
    }

    func testSOSIsRecorded() {
        let (store, _) = makeStore()
        XCTAssertNil(store.settings.lastSOSAt)
        store.markSOS(at: base)
        XCTAssertEqual(store.settings.lastSOSAt, base)
    }

    func testStateSurvivesReload() {
        let name = "ncr.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!

        let first = RescueStore(defaults: defaults)
        first.toggle(first.steps[0], at: base)
        first.setPartnerName("みか")
        first.addCustomStep("寝かしつけ", isPro: true)
        first.reset(at: base.addingTimeInterval(300))

        let second = RescueStore(defaults: defaults)
        XCTAssertEqual(second.settings.partnerName, "みか")
        XCTAssertEqual(second.past.count, 1)
        XCTAssertEqual(second.steps.last?.title, "寝かしつけ")
        XCTAssertNil(second.current)
    }

    // MARK: - フローチャート（はい／いいえ）

    func testCurrentStepStartsAtTheTop() {
        let (store, _) = makeStore()
        XCTAssertEqual(store.currentStep?.title, "おむつ")
        XCTAssertEqual(store.flowProgress.currentIndex, 0)
        XCTAssertEqual(store.flowProgress.states.first, FlowNodeState.current)
    }

    func testMarkCurrentDoneRecordsAndAdvances() {
        let (store, _) = makeStore()
        let diaper = store.steps[0]

        XCTAssertTrue(store.markCurrentDone(at: base))
        XCTAssertEqual(store.checkedAt(diaper), base)
        XCTAssertEqual(store.doneCount, 1)
        XCTAssertEqual(store.currentStep?.title, "ミルク・授乳")
    }

    func testSkipCurrentStartsSessionAndMovesOn() {
        let (store, _) = makeStore()

        XCTAssertTrue(store.skipCurrent(at: base))
        XCTAssertNotNil(store.current)
        XCTAssertEqual(store.current?.startedAt, base)
        XCTAssertEqual(store.current?.skippedStepIDs, [DefaultFlow.diaper])
        XCTAssertEqual(store.currentStep?.title, "ミルク・授乳")
        XCTAssertEqual(store.doneCount, 0)
        XCTAssertEqual(store.flowProgress.skippedCount, 1)
        XCTAssertFalse(store.canUndoReset)
    }

    func testCheckingASkippedStepClearsTheSkip() {
        let (store, _) = makeStore()
        let diaper = store.steps[0]
        store.skipCurrent(at: base)

        store.toggle(diaper, at: base.addingTimeInterval(10))
        XCTAssertEqual(store.checkedAt(diaper), base.addingTimeInterval(10))
        XCTAssertFalse(store.current?.isSkipped(stepID: diaper.id) ?? true)
        XCTAssertEqual(store.currentStep?.title, "ミルク・授乳")
    }

    func testSkipsSurviveReload() {
        let name = "ncr.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!

        let first = RescueStore(defaults: defaults)
        first.skipCurrent(at: base)

        let second = RescueStore(defaults: defaults)
        XCTAssertEqual(second.current?.skippedStepIDs, [DefaultFlow.diaper])
        XCTAssertEqual(second.currentStep?.title, "ミルク・授乳")
    }

    func testResetKeepsSkipsAndUndoBringsThemBack() {
        let (store, _) = makeStore()
        store.skipCurrent(at: base)

        store.reset(at: base.addingTimeInterval(60))
        XCTAssertEqual(store.past.first?.skippedStepIDs, [DefaultFlow.diaper])
        XCTAssertNil(store.current)

        XCTAssertTrue(store.undoReset())
        XCTAssertEqual(store.current?.skippedStepIDs, [DefaultFlow.diaper])
        XCTAssertEqual(store.currentStep?.title, "ミルク・授乳")
    }

    func testEverythingSkippedFinishesTheFlow() {
        let (store, _) = makeStore()
        for _ in store.steps {
            XCTAssertTrue(store.skipCurrent(at: base))
        }

        XCTAssertNil(store.currentStep)
        XCTAssertTrue(store.flowProgress.isFinished)
        XCTAssertEqual(store.flowProgress.skippedCount, store.totalCount)
        XCTAssertFalse(store.markCurrentDone(at: base))
        XCTAssertFalse(store.skipCurrent(at: base))
    }
}
