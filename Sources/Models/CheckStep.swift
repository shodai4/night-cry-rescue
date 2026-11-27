import Foundation

/// 泣き対応の1項目。並び順と中身は端末の中だけに置く。
struct CheckStep: Identifiable, Codable, Equatable, Hashable {
    var id: UUID
    var title: String
    var isCustom: Bool

    init(id: UUID = UUID(), title: String, isCustom: Bool = false) {
        self.id = id
        self.title = title
        self.isCustom = isCustom
    }
}

/// 最初から入っている並び。深夜に迷わない、いつもの順。
enum DefaultFlow {
    static let diaper = UUID(uuidString: "0A1F2B3C-0000-4000-8000-000000000001")!
    static let milk = UUID(uuidString: "0A1F2B3C-0000-4000-8000-000000000002")!
    static let burp = UUID(uuidString: "0A1F2B3C-0000-4000-8000-000000000003")!
    static let room = UUID(uuidString: "0A1F2B3C-0000-4000-8000-000000000004")!
    static let hold = UUID(uuidString: "0A1F2B3C-0000-4000-8000-000000000005")!
    static let watch = UUID(uuidString: "0A1F2B3C-0000-4000-8000-000000000006")!

    static let steps: [CheckStep] = [
        CheckStep(id: diaper, title: "おむつ"),
        CheckStep(id: milk, title: "ミルク・授乳"),
        CheckStep(id: burp, title: "ゲップ"),
        CheckStep(id: room, title: "室温・服装"),
        CheckStep(id: hold, title: "抱っこ"),
        CheckStep(id: watch, title: "見守り待機"),
    ]

    static let titles: [String] = steps.map(\.title)
}
