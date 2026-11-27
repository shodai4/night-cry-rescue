import XCTest
@testable import NightCryRescue

final class SoundCatalogTests: XCTestCase {
    func testFiveSounds() {
        XCTAssertEqual(SoundCatalog.all.count, 5)
        XCTAssertEqual(SoundCatalog.all.map(\.id), [.whiteNoise, .rain, .dryer, .heartbeat, .plasticBag])
    }

    func testFreeSounds() {
        XCTAssertEqual(SoundCatalog.freeIDs, [.whiteNoise, .rain])
        XCTAssertTrue(SoundCatalog.isUnlocked(.whiteNoise, isPro: false))
        XCTAssertTrue(SoundCatalog.isUnlocked(.rain, isPro: false))
        XCTAssertFalse(SoundCatalog.isUnlocked(.dryer, isPro: false))
        XCTAssertFalse(SoundCatalog.isUnlocked(.heartbeat, isPro: false))
        XCTAssertFalse(SoundCatalog.isUnlocked(.plasticBag, isPro: false))
    }

    func testProSounds() {
        XCTAssertEqual(SoundCatalog.proIDs, [.dryer, .heartbeat, .plasticBag])
        for id in SoundCatalog.proIDs {
            XCTAssertTrue(SoundCatalog.isUnlocked(id, isPro: true))
        }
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

    func testDefaultSoundIsFree() {
        XCTAssertTrue(SoundCatalog.freeIDs.contains(SoundCatalog.defaultID))
    }

    func testSoundLookupFallsBackToFirst() {
        XCTAssertEqual(SoundCatalog.sound(.rain).title, "雨音")
    }
}
