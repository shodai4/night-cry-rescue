import Foundation

/// 音の種類。ファイル名は rawValue。
enum SoundID: String, CaseIterable, Codable {
    case whiteNoise = "white_noise"
    case rain
    case dryer
    case heartbeat
    case plasticBag = "plastic_bag"

    var fileName: String { rawValue }
    var fileExtension: String { "wav" }
}

/// 一本のサウンド。
struct RescueSound: Identifiable, Equatable {
    let id: SoundID
    let title: String
    let caption: String
    let isPro: Bool
    /// 音源ごとの、耳に届く大きさの微調整。
    let gain: Float

    var fileName: String { id.fileName }
    var fileExtension: String { id.fileExtension }
}

enum SoundCatalog {
    /// 無料で使える音。まずはこの二つで足りることが多い。
    static let freeIDs: Set<SoundID> = [.whiteNoise, .rain]

    static let all: [RescueSound] = [
        RescueSound(id: .whiteNoise, title: "ホワイトノイズ", caption: "一定のざらつき", isPro: false, gain: 1.0),
        RescueSound(id: .rain, title: "雨音", caption: "細かい雨だれ", isPro: false, gain: 1.0),
        RescueSound(id: .dryer, title: "ドライヤー", caption: "太い風の音", isPro: true, gain: 0.95),
        RescueSound(id: .heartbeat, title: "心音", caption: "ゆっくりした鼓動", isPro: true, gain: 1.05),
        RescueSound(id: .plasticBag, title: "ビニール袋", caption: "かさつく音", isPro: true, gain: 1.6),
    ]

    static var proIDs: [SoundID] {
        all.filter(\.isPro).map(\.id)
    }

    static func sound(_ id: SoundID) -> RescueSound {
        all.first { $0.id == id } ?? all[0]
    }

    static func isUnlocked(_ id: SoundID, isPro: Bool) -> Bool {
        isPro || freeIDs.contains(id)
    }

    /// 最初に流す音。雨音は、どの家庭でも通りやすい。
    static let defaultID: SoundID = .rain
}
