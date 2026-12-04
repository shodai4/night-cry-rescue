import XCTest
@testable import NightCryRescue

final class SoundCatalogTests: XCTestCase {
    func testThirteenSounds() {
        XCTAssertEqual(SoundCatalog.all.count, 13)
        XCTAssertEqual(
            SoundCatalog.all.map(\.id),
            [
                .whiteNoise, .rain, .plasticBag,
                .dryer, .vacuum, .ventilation,
                .waves, .stream,
                .train, .car, .bonfire,
                .heartbeat, .shushing,
            ]
        )
    }

    func testFreeSounds() {
        XCTAssertEqual(SoundCatalog.freeIDs, [.whiteNoise, .rain, .dryer, .heartbeat])
        XCTAssertTrue(SoundCatalog.isUnlocked(.whiteNoise, isPro: false))
        XCTAssertTrue(SoundCatalog.isUnlocked(.rain, isPro: false))
        XCTAssertTrue(SoundCatalog.isUnlocked(.dryer, isPro: false))
        XCTAssertTrue(SoundCatalog.isUnlocked(.heartbeat, isPro: false))
        XCTAssertFalse(SoundCatalog.isUnlocked(.plasticBag, isPro: false))
        XCTAssertFalse(SoundCatalog.isUnlocked(.vacuum, isPro: false))
        XCTAssertFalse(SoundCatalog.isUnlocked(.ventilation, isPro: false))
        XCTAssertFalse(SoundCatalog.isUnlocked(.waves, isPro: false))
        XCTAssertFalse(SoundCatalog.isUnlocked(.stream, isPro: false))
        XCTAssertFalse(SoundCatalog.isUnlocked(.train, isPro: false))
        XCTAssertFalse(SoundCatalog.isUnlocked(.car, isPro: false))
        XCTAssertFalse(SoundCatalog.isUnlocked(.bonfire, isPro: false))
        XCTAssertFalse(SoundCatalog.isUnlocked(.shushing, isPro: false))
    }

    func testProSounds() {
        XCTAssertEqual(
            SoundCatalog.proIDs,
            [.plasticBag, .vacuum, .ventilation, .waves, .stream, .train, .car, .bonfire, .shushing]
        )
        XCTAssertEqual(SoundCatalog.proIDs.count, 9)
        for id in SoundCatalog.proIDs {
            XCTAssertTrue(SoundCatalog.isUnlocked(id, isPro: true))
        }
    }

    func testCategoriesCoverEverySoundOnce() {
        let grouped = SoundCategory.allCases.flatMap { SoundCatalog.sounds(in: $0) }
        XCTAssertEqual(grouped.map(\.id), SoundCatalog.all.map(\.id))
        for category in SoundCategory.allCases {
            XCTAssertFalse(SoundCatalog.sounds(in: category).isEmpty, category.title)
        }
        XCTAssertEqual(Set(SoundCategory.allCases.map(\.title)).count, SoundCategory.allCases.count)
    }

    func testFileNamesMatchRawValues() {
        for sound in SoundCatalog.all {
            XCTAssertEqual(sound.fileName, sound.id.rawValue)
            XCTAssertEqual(sound.fileExtension, "wav")
            XCTAssertFalse(sound.title.isEmpty)
            XCTAssertFalse(sound.caption.isEmpty)
            XCTAssertGreaterThan(sound.gain, 0)
        }
    }

    func testSymbolsAreDistinct() {
        let symbols = SoundCatalog.all.map(\.symbol)
        for symbol in symbols {
            XCTAssertFalse(symbol.isEmpty)
            XCTAssertFalse(symbol.contains(" "), "SF Symbols の名前は空白を含みません: \(symbol)")
        }
        XCTAssertEqual(Set(symbols).count, symbols.count, "同じ絵が二つあります")
    }

    func testTitlesAndCaptionsAreShort() {
        for sound in SoundCatalog.all {
            // 一覧は1行で切るので、長いと読めなくなる。
            XCTAssertLessThanOrEqual(sound.title.count, 8, sound.title)
            XCTAssertLessThanOrEqual(sound.caption.count, 8, sound.caption)
        }
    }

    func testDefaultSoundIsFree() {
        XCTAssertTrue(SoundCatalog.freeIDs.contains(SoundCatalog.defaultID))
    }

    func testSoundLookupFallsBackToFirst() {
        XCTAssertEqual(SoundCatalog.sound(.rain).title, "雨音")
        XCTAssertEqual(SoundCatalog.sound(.shushing).title, "シーシー音")
    }
}
