import UIKit
import XCTest

final class KyoSettingsSearchFieldUITests: XCTestCase {
    @MainActor
    func testRealFieldRepairsUnreadableDarkThemeAndKeepsLegibleLightThemeColors() {
        func color(_ rgb: UInt32) -> UIColor {
            UIColor(red: CGFloat((rgb >> 16) & 255) / 255,
                    green: CGFloat((rgb >> 8) & 255) / 255,
                    blue: CGFloat(rgb & 255) / 255, alpha: 1)
        }
        let root = UIView(frame: CGRect(x: 0, y: 0, width: 390, height: 100))
        let list = UIView(frame: root.bounds)
        root.addSubview(list)
        let field = AstroSettingsSearchField(frame: CGRect(x: 16, y: 12, width: 358, height: 44))
        list.addSubview(field)
        field.caption.text = "Поиск"
        // Dark, tinted Telegram panel: the separate NAVIGATION palette supplied
        // black icons and dim text tuned to a different background.
        let darkBase = color(0x16151d)
        root.backgroundColor = darkBase
        list.backgroundColor = UIColor.white.withAlphaComponent(0.1)
        field.backgroundColor = color(0x574259).withAlphaComponent(0.45)
        field.ink = .init(listBackground: darkBase, fallbackBackground: .black, primary: .black,
                          query: UIColor.white.withAlphaComponent(0.25), caption: color(0x8f8f8f), icon: .black)
        field.setNeedsLayout()
        field.layoutIfNeeded()
        XCTAssertEqual(field.textColor, color(0xebebef))
        XCTAssertEqual(field.caption.textColor, color(0xebebef))
        XCTAssertEqual(field.loupe.tintColor, color(0xebebef))

        // Reuse the same settings row as the theme changes; keep a readable
        // transparent color exactly, instead of incorrectly forcing white.
        root.backgroundColor = .white
        list.backgroundColor = UIColor.black.withAlphaComponent(0.15)
        field.backgroundColor = UIColor.black.withAlphaComponent(0.1)
        let original = UIColor.black.withAlphaComponent(0.85)
        field.ink = .init(listBackground: .white, fallbackBackground: .white, primary: .black,
                          query: .black, caption: original, icon: original)
        field.setNeedsLayout()
        field.layoutIfNeeded()
        XCTAssertEqual(field.textColor, UIColor.black)
        XCTAssertEqual(field.caption.textColor, original)
        XCTAssertEqual(field.loupe.tintColor, original)
    }
}
