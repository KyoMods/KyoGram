import Foundation
import TelegramCore
import XCTest

final class AstroDeviceStickerFavoritesTests: XCTestCase {
    func testInstalledStickerOrderAndDuplicateReferences() {
        let references = [
            AstroDeviceStickerFavorite(packId: 7, fileId: 8),
            AstroDeviceStickerFavorite(packId: 7, fileId: 9),
            AstroDeviceStickerFavorite(packId: 5, fileId: 8),
            AstroDeviceStickerFavorite(packId: 3, fileId: 10),
            AstroDeviceStickerFavorite(packId: 0, fileId: 11)
        ]
        XCTAssertEqual(AstroDeviceStickerFavorite.displayOrder(references: references, availableInPack: [7: [8], 3: [10], 0: [11]]), [references[0], references[3]])
    }

    func testRemovedStickerFromStillInstalledPackReleasesADeviceSlot() {
        let ids = (1...AstroDeviceStickerFavorite.limit).map(Int64.init)
        let old = ids.map { AstroDeviceStickerFavorite(packId: 7, fileId: $0) }
        let replacement = AstroDeviceStickerFavorite(packId: 7, fileId: 999)
        let stillAvailable = Set(ids.dropLast() + [replacement.fileId])
        let retained = AstroDeviceStickerFavorite.displayOrder(references: old, availableInPack: [7: stillAvailable])
        XCTAssertEqual(retained.count, AstroDeviceStickerFavorite.limit - 1)
        XCTAssertEqual(AstroDeviceStickerFavorite.displayOrder(references: [replacement] + retained, availableInPack: [7: stillAvailable]), [replacement] + retained)
        XCTAssertTrue(AstroDeviceStickerFavorite.displayOrder(references: [replacement], availableInPack: [8: [replacement.fileId]]).isEmpty)
    }

    func testPersistedReferenceContainsOnlyIdentifiersAndDisplayIsBounded() throws {
        let first = AstroDeviceStickerFavorite(packId: 100, fileId: 3)
        let encoded = try JSONEncoder().encode(first)
        let data = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Int64])
        XCTAssertEqual(data, ["packId": 100, "fileId": 3])
        XCTAssertEqual(try JSONDecoder().decode(AstroDeviceStickerFavorite.self, from: encoded), first)
        let ids = (1...200).map(Int64.init)
        let references = ids.map { AstroDeviceStickerFavorite(packId: 100, fileId: $0) }
        XCTAssertEqual(AstroDeviceStickerFavorite.displayOrder(references: references, availableInPack: [100: Set(ids)]), Array(references.prefix(AstroDeviceStickerFavorite.limit)))
    }
}
