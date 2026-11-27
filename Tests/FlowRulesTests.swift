import XCTest
@testable import NightCryRescue

final class FlowRulesTests: XCTestCase {
    func testDefaultFlowOrder() {
        XCTAssertEqual(DefaultFlow.titles, ["おむつ", "ミルク・授乳", "ゲップ", "室温・服装", "抱っこ", "見守り待機"])
        XCTAssertEqual(Set(DefaultFlow.steps.map(\.id)).count, 6)
        XCTAssertTrue(DefaultFlow.steps.allSatisfy { !$0.isCustom })
    }

    func testEditingNeedsPro() {
        XCTAssertFalse(FlowRules.canEdit(isPro: false))
        XCTAssertTrue(FlowRules.canEdit(isPro: true))
        XCTAssertFalse(FlowRules.canAddCustom(isPro: false, customCount: 0))
        XCTAssertTrue(FlowRules.canAddCustom(isPro: true, customCount: 0))
        XCTAssertFalse(FlowRules.canAddCustom(isPro: true, customCount: FlowRules.maxCustomSteps))
    }

    func testTitleNormalization() {
        XCTAssertEqual(FlowRules.normalizedTitle("  寝かしつけ  "), "寝かしつけ")
        XCTAssertEqual(FlowRules.normalizedTitle("おむつ  交換"), "おむつ 交換")
        XCTAssertEqual(FlowRules.normalizedTitle("あ\nい"), "あ い")
        XCTAssertEqual(FlowRules.normalizedTitle(""), "")
        XCTAssertEqual(FlowRules.normalizedTitle("        "), "")
    }

    func testTitleIsTrimmedToLimit() {
        let long = String(repeating: "あ", count: 20)
        XCTAssertEqual(FlowRules.normalizedTitle(long).count, FlowRules.maxTitleLength)
        XCTAssertTrue(FlowRules.isValidTitle("ゲップ"))
        XCTAssertFalse(FlowRules.isValidTitle("   "))
    }

    func testMoveToTop() {
        let items = ["A", "B", "C", "D"]
        XCTAssertEqual(FlowRules.move(items, from: IndexSet(integer: 3), to: 0), ["D", "A", "B", "C"])
    }

    func testMoveToEnd() {
        let items = ["A", "B", "C", "D"]
        XCTAssertEqual(FlowRules.move(items, from: IndexSet(integer: 0), to: 4), ["B", "C", "D", "A"])
    }

    func testMoveSeveralRows() {
        let items = ["A", "B", "C", "D"]
        XCTAssertEqual(FlowRules.move(items, from: IndexSet([1, 2]), to: 0), ["B", "C", "A", "D"])
        XCTAssertEqual(FlowRules.move(items, from: IndexSet([0, 1]), to: 4), ["C", "D", "A", "B"])
    }

    func testMoveWithoutChange() {
        let items = ["A", "B", "C"]
        XCTAssertEqual(FlowRules.move(items, from: IndexSet(), to: 1), items)
        XCTAssertEqual(FlowRules.move(items, from: IndexSet(integer: 1), to: 2), items)
    }

    func testOnlyCustomStepsCanBeRemoved() {
        let custom = CheckStep(title: "寝かしつけ", isCustom: true)
        XCTAssertFalse(FlowRules.canRemove(DefaultFlow.steps[0]))
        XCTAssertTrue(FlowRules.canRemove(custom))
        XCTAssertEqual(FlowRules.removing(DefaultFlow.steps, id: DefaultFlow.diaper).count, 5)
        XCTAssertEqual(FlowRules.customCount(DefaultFlow.steps + [custom]), 1)
    }
}
