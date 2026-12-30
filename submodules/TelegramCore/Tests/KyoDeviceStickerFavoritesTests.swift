import Foundation
import TelegramCore
import XCTest

final class KyoDeviceStickerFavoritesTests: XCTestCase {
    func testInstalledStickerOrderAndDuplicateReferences() {
        let references = [
            KyoDeviceStickerFavorite(packId: 7, fileId: 8),
            KyoDeviceStickerFavorite(packId: 7, fileId: 9),
            KyoDeviceStickerFavorite(packId: 5, fileId: 8),
            KyoDeviceStickerFavorite(packId: 3, fileId: 10),
            KyoDeviceStickerFavorite(packId: 0, fileId: 11)
        ]
        XCTAssertEqual(KyoDeviceStickerFavorite.displayOrder(references: references, availableInPack: [7: [8], 3: [10], 0: [11]]), [references[0], references[3]])
    }

    func testRemovedStickerFromStillInstalledPackReleasesADeviceSlot() {
        let ids = (1...KyoDeviceStickerFavorite.limit).map(Int64.init)
        let old = ids.map { KyoDeviceStickerFavorite(packId: 7, fileId: $0) }
        let replacement = KyoDeviceStickerFavorite(packId: 7, fileId: 999)
        let stillAvailable = Set(ids.dropLast() + [replacement.fileId])
        let retained = KyoDeviceStickerFavorite.displayOrder(references: old, availableInPack: [7: stillAvailable])
        XCTAssertEqual(retained.count, KyoDeviceStickerFavorite.limit - 1)
        XCTAssertEqual(KyoDeviceStickerFavorite.displayOrder(references: [replacement] + retained, availableInPack: [7: stillAvailable]), [replacement] + retained)
        XCTAssertTrue(KyoDeviceStickerFavorite.displayOrder(references: [replacement], availableInPack: [8: [replacement.fileId]]).isEmpty)
    }

    func testPersistedReferenceContainsOnlyIdentifiersAndDisplayIsBounded() throws {
        let first = KyoDeviceStickerFavorite(packId: 100, fileId: 3)
        let encoded = try JSONEncoder().encode(first)
        let data = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Int64])
        XCTAssertEqual(data, ["packId": 100, "fileId": 3])
        XCTAssertEqual(try JSONDecoder().decode(KyoDeviceStickerFavorite.self, from: encoded), first)
        let ids = (1...200).map(Int64.init)
        let references = ids.map { KyoDeviceStickerFavorite(packId: 100, fileId: $0) }
        XCTAssertEqual(KyoDeviceStickerFavorite.displayOrder(references: references, availableInPack: [100: Set(ids)]), Array(references.prefix(KyoDeviceStickerFavorite.limit)))
    }
}
