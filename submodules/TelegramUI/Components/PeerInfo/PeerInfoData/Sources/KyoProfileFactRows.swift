import Foundation
import AstroSettings
import TelegramCore
import TelegramPresentationData

/// Both profile screens read these optional rows from the same Telegram data.
public func kyoAdditionalProfileFact(
    peer: EnginePeer, accountPeerId: EnginePeer.Id, isSecretChat: Bool,
    options: AstroProfilePreferences, strings: PresentationStrings
) -> (id: String, label: String, value: String)? {
    let source: AstroProfilePreferences.FactSource
    switch peer {
    case let .user(user):
        source = .person(isSelf: user.id == accountPeerId, isBot: user.botInfo != nil,
                         isDeleted: user.isDeleted, mutual: user.flags.contains(.mutualContact))
    case let .legacyGroup(group):
        source = .group(created: group.creationDate)
    case let .channel(channel):
        source = .channel(date: channel.creationDate, hasLeft: channel.participationStatus == .left)
    default:
        return nil
    }
    guard let fact = options.fact(from: source, isSecretChat: isSecretChat) else { return nil }
    switch fact {
    case let .mutual(mutual):
        return ("astroMutualContact", strings.kyoText("Profile.Value.Mutual", "Mutual contact", "Взаимный контакт"),
                mutual ? strings.Common_Yes : strings.Common_No)
    case let .created(timestamp):
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: strings.baseLanguageCode)
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        return ("astroCreated", strings.kyoText("Profile.Value.Created", "Created", "Дата создания"),
                formatter.string(from: Date(timeIntervalSince1970: TimeInterval(timestamp))))
    }
}
