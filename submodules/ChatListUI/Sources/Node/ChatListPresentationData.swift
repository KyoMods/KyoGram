import Foundation
import AstroSettings
import UIKit
import TelegramPresentationData
import TelegramUIPreferences

public final class ChatListPresentationData {
    public let theme: PresentationTheme
    public let fontSize: PresentationFontSize
    public let strings: PresentationStrings
    public let dateTimeFormat: PresentationDateTimeFormat
    public let nameSortOrder: PresentationPersonNameOrder
    public let nameDisplayOrder: PresentationPersonNameOrder
    public let disableAnimations: Bool
    public static let astroAppearanceDidChange = AstroChatListPreferences.didChange

    public var hasCurrentAstroAppearance: Bool {
        return self.astroAppearance == AstroChatListPreferences().appearance
    }

    let astroAppearance: AstroChatListAppearance
    let astroReadingLayoutAvailable: Bool
    
    public init(theme: PresentationTheme, fontSize: PresentationFontSize, strings: PresentationStrings, dateTimeFormat: PresentationDateTimeFormat, nameSortOrder: PresentationPersonNameOrder, nameDisplayOrder: PresentationPersonNameOrder, disableAnimations: Bool, astroReadingLayoutAvailable: Bool = false) {
        self.theme = theme
        self.fontSize = fontSize
        self.strings = strings
        self.dateTimeFormat = dateTimeFormat
        self.nameSortOrder = nameSortOrder
        self.nameDisplayOrder = nameDisplayOrder
        self.disableAnimations = disableAnimations
        self.astroAppearance = AstroChatListPreferences().appearance
        self.astroReadingLayoutAvailable = astroReadingLayoutAvailable
    }
}
