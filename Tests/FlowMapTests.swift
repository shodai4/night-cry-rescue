import XCTest
@testable import NightCryRescue

final class FlowMapTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_800_000_000)

    private var steps: [CheckStep] {
        [
            CheckStep(title: "おむつ"),
            CheckStep(title: "ミルク"),
            CheckStep(title: "ゲップ"),
        ]
    }

    private func session(done: [CheckStep] = [], skipped: [CheckStep] = []) -> RescueSession {
        RescueSession(
            startedAt: base,
            entries: done.map { CheckEntry(stepID: $0.id, title: $0.title, at: base) },
            skippedStepIDs: skipped.map(\.id)
        )
    }

    func testEmptySessionStandsAtTheFirstNode() {
        let steps = self.steps
        let progress = FlowMap.progress(steps: steps, session: nil)

        XCTAssertEqual(progress.states, [.current, .pending, .pending])
        XCTAssertEqual(progress.currentIndex, 0)
        XCTAssertEqual(progress.doneCount, 0)
        XCTAssertEqual(progress.skippedCount, 0)
        XCTAssertFalse(progress.isFinished)
    }

    func testDoneNodeMovesTheCurrentOneDown() {
        let steps = self.steps
        let progress = FlowMap.progress(steps: steps, session: session(done: [steps[0]]))

        XCTAssertEqual(progress.states, [.done, .current, .pending])
        XCTAssertEqual(progress.currentIndex, 1)
        XCTAssertEqual(progress.doneCount, 1)
    }

    func testSkippedNodeIsPassedButStaysVisible() {
        let steps = self.steps
        let progress = FlowMap.progress(steps: steps, session: session(skipped: [steps[0]]))

        XCTAssertEqual(progress.states, [.skipped, .current, .pending])
        XCTAssertEqual(progress.currentIndex, 1)
        XCTAssertEqual(progress.doneCount, 0)
        XCTAssertEqual(progress.skippedCount, 1)
        XCTAssertEqual(progress.resolvedCount, 1)
    }

    func testTheCurrentIsTheFirstUnresolvedNode() {
        let steps = self.steps
        let progress = FlowMap.progress(steps: steps, session: session(done: [steps[2]], skipped: [steps[0]]))

        XCTAssertEqual(progress.states, [.skipped, .current, .done])
        XCTAssertEqual(progress.currentIndex, 1)
        XCTAssertEqual(progress.doneCount, 1)
        XCTAssertEqual(progress.skippedCount, 1)
    }

    func testDoneWinsWhenTheSameNodeIsAlsoSkipped() {
        let steps = self.steps
        let progress = FlowMap.progress(
            steps: steps,
            session: session(done: [steps[0]], skipped: [steps[0]])
        )

        XCTAssertEqual(progress.states, [.done, .current, .pending])
        XCTAssertEqual(progress.doneCount, 1)
        XCTAssertEqual(progress.skippedCount, 0)
    }

    func testEverythingResolvedFinishesTheFlow() {
        let steps = self.steps
        let progress = FlowMap.progress(steps: steps, session: session(done: [steps[0], steps[1]], skipped: [steps[2]]))

        XCTAssertEqual(progress.states, [.done, .done, .skipped])
        XCTAssertNil(progress.currentIndex)
        XCTAssertTrue(progress.isFinished)
        XCTAssertEqual(progress.resolvedCount, 3)
    }

    func testUnknownSkippedIDsAreIgnored() {
        let steps = self.steps
        let stranger = CheckStep(title: "ならびにない")
        let progress = FlowMap.progress(steps: steps, session: session(skipped: [stranger]))

        XCTAssertEqual(progress.states, [.current, .pending, .pending])
        XCTAssertEqual(progress.skippedCount, 0)
    }

    func testNoStepsMeansFinished() {
        let progress = FlowMap.progress(steps: [], session: session())

        XCTAssertTrue(progress.states.isEmpty)
        XCTAssertNil(progress.currentIndex)
        XCTAssertTrue(progress.isFinished)
        XCTAssertEqual(progress, FlowProgress.empty)
    }

    func testOlderSavedSessionDecodesWithoutSkips() throws {
        let json = """
        {"id":"0A1F2B3C-0000-4000-8000-0000000000FF","startedAt":1800000000,"entries":[]}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        let session = try decoder.decode(RescueSession.self, from: Data(json.utf8))

        XCTAssertEqual(session.startedAt, base)
        XCTAssertTrue(session.skippedStepIDs.isEmpty)
        XCTAssertTrue(session.entries.isEmpty)
    }
}
