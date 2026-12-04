import Foundation

/// 音の種類。ファイル名は rawValue。
enum SoundID: String, CaseIterable, Codable {
    case whiteNoise = "white_noise"
    case rain
    case plasticBag = "plastic_bag"
    case dryer
    case vacuum
    case ventilation
    case waves
    case stream
    case train
    case car
    case bonfire
    case heartbeat
    case shushing

    var fileName: String { rawValue }
    var fileExtension: String { "wav" }
}

/// 音のまとまり。サウンド画面の見出しになる。
enum SoundCategory: String, CaseIterable, Identifiable {
    case hush
    case home
    case water
    case outside
    case close

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hush: return "ざわめき"
        case .home: return "家の音"
        case .water: return "水の音"
        case .outside: return "そとの音"
        case .close: return "こもり"
        }
    }
}

/// 一本のサウンド。
struct RescueSound: Identifiable, Equatable {
    let id: SoundID
    let title: String
    let caption: String
    let category: SoundCategory
    /// 一覧に出す小さな絵。SF Symbols の名前。
    let symbol: String
    let isPro: Bool
    /// 音源ごとの、耳に届く大きさの微調整。
    let gain: Float

    var fileName: String { id.fileName }
    var fileExtension: String { id.fileExtension }
}

enum SoundCatalog {
    /// 無料で使える音。まずはこの四つで足りることが多い。
    static let freeIDs: Set<SoundID> = [.whiteNoise, .rain, .dryer, .heartbeat]

    static let all: [RescueSound] = [
        RescueSound(id: .whiteNoise, title: "ホワイトノイズ", caption: "一定のざらつき", category: .hush, symbol: "waveform", isPro: false, gain: 1.0),
        RescueSound(id: .rain, title: "雨音", caption: "細かい雨だれ", category: .hush, symbol: "cloud.rain", isPro: false, gain: 1.0),
        RescueSound(id: .plasticBag, title: "ビニール袋", caption: "かさつく音", category: .hush, symbol: "bag", isPro: true, gain: 1.6),
        RescueSound(id: .dryer, title: "ドライヤー", caption: "太い風の音", category: .home, symbol: "wind", isPro: false, gain: 0.95),
        RescueSound(id: .vacuum, title: "掃除機", caption: "低いごう音", category: .home, symbol: "tornado", isPro: true, gain: 0.95),
        RescueSound(id: .ventilation, title: "換気扇", caption: "細かな風切り", category: .home, symbol: "fan", isPro: true, gain: 1.0),
        RescueSound(id: .waves, title: "波の音", caption: "寄せて返す", category: .water, symbol: "water.waves", isPro: true, gain: 1.0),
        RescueSound(id: .stream, title: "小川", caption: "さらさら流れる", category: .water, symbol: "drop", isPro: true, gain: 1.05),
        RescueSound(id: .train, title: "電車", caption: "遠くの走行音", category: .outside, symbol: "tram", isPro: true, gain: 0.95),
        RescueSound(id: .car, title: "車", caption: "低い走行音", category: .outside, symbol: "car", isPro: true, gain: 0.95),
        RescueSound(id: .bonfire, title: "焚き火", caption: "はぜる音", category: .outside, symbol: "flame", isPro: true, gain: 1.15),
        RescueSound(id: .heartbeat, title: "心音", caption: "ゆっくりした鼓動", category: .close, symbol: "heart", isPro: false, gain: 1.05),
        RescueSound(id: .shushing, title: "シーシー音", caption: "静かな「シー」", category: .close, symbol: "zzz", isPro: true, gain: 1.0),
    ]

    static var proIDs: [SoundID] {
        all.filter(\.isPro).map(\.id)
    }

    static func sounds(in category: SoundCategory) -> [RescueSound] {
        all.filter { $0.category == category }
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
