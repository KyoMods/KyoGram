import Foundation
import WidgetItems
import XCTest

final class WidgetPresentationDataTests: XCTestCase {
    func testOlderWidgetFileDecodesWithoutKyoGramLabels() throws {
        let legacy = WidgetPresentationData.default
        let encoded = try JSONEncoder().encode(legacy)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        XCTAssertNil(object["kyoActivityCaption"])
        XCTAssertNil(object["kyoActivityArtworkLabel"])
        let decoded = try JSONDecoder().decode(WidgetPresentationData.self, from: encoded)
        XCTAssertEqual(decoded, legacy)
        XCTAssertNil(decoded.kyoActivityCaption)
        XCTAssertNil(decoded.kyoActivityArtworkLabel)
    }

    func testLocalizedLabelsSurviveRoundTripAndLegacyReadersIgnoreThem() throws {
        struct LegacySubset: Decodable {
            let chatSavedMessages: String
        }
        var localized = WidgetPresentationData.default
        localized.kyoActivityCaption = "Фоновые уведомления"
        localized.kyoActivityArtworkLabel = "Банан"
        let encoded = try JSONEncoder().encode(localized)
        XCTAssertEqual(try JSONDecoder().decode(WidgetPresentationData.self, from: encoded), localized)
        XCTAssertEqual(try JSONDecoder().decode(LegacySubset.self, from: encoded).chatSavedMessages, localized.chatSavedMessages)
    }
}
