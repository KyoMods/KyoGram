import Foundation
import AstroSettings
import Postbox
import SwiftSignalKit

private func astroDeviceChatFavoriteReactionsKey(accountRecordId: AccountRecordId, peerId: PeerId) -> ValueBoxKey {
    let key = ValueBoxKey(length: 20)
    key.setInt32(0, value: 0x41534352) // "ASCR", separate from the text-scale preference.
    key.setInt64(4, value: accountRecordId.int64)
    key.setInt64(12, value: peerId.toInt64())
    return key
}

public struct AstroDeviceChatFavoriteReactionState {
    public let preferred: AstroChatFavoriteReactions
    public let allowedBuiltinKeys: Set<String>
}

public enum AstroDeviceChatFavoriteChange {
    case set(String, enabled: Bool)
    case clear
}

public enum AstroDeviceChatFavoriteResult {
    case saved
    case limitReached
    case unavailable
}

private func astroAllowedFreeReactionKeys(_ reactions: AvailableReactions?) -> Set<String> {
    guard let reactions else { return [] }
    return Set(reactions.reactions.compactMap { reaction -> String? in
        guard reaction.isEnabled, !reaction.isPremium, case let .builtin(key) = reaction.value,
              AstroChatFavoriteReactions.isValid(key) else { return nil }
        return key
    })
}

/// Reads only a device preference and the ordinary builtins in Telegram's already-cached list.
public func astroDeviceChatFavoriteReactionState(account: Account, peerId: PeerId) -> Signal<AstroDeviceChatFavoriteReactionState?, NoError> {
    return account.postbox.transaction { transaction in
        guard astroCanCustomizeDeviceChatPresentation(account: account, transaction: transaction, peerId: peerId) else { return nil }
        let key = astroDeviceChatFavoriteReactionsKey(accountRecordId: account.id, peerId: peerId)
        let preferred = transaction.getPreferencesEntry(key: key)?.get(AstroChatFavoriteReactions.self) ?? AstroChatFavoriteReactions()
        return AstroDeviceChatFavoriteReactionState(preferred: preferred, allowedBuiltinKeys: astroAllowedFreeReactionKeys(_internal_cachedAvailableReactions(transaction: transaction)))
    }
}

public func astroUpdateDeviceChatFavoriteReactions(account: Account, peerId: PeerId, change: AstroDeviceChatFavoriteChange) -> Signal<AstroDeviceChatFavoriteResult, NoError> {
    return account.postbox.transaction { transaction in
        guard astroCanCustomizeDeviceChatPresentation(account: account, transaction: transaction, peerId: peerId) else { return .unavailable }
        let key = astroDeviceChatFavoriteReactionsKey(accountRecordId: account.id, peerId: peerId)
        switch change {
        case .clear:
            transaction.updatePreferencesEntry(key: key) { _ in nil }
            return .saved
        case let .set(reaction, enabled):
            guard AstroChatFavoriteReactions.isValid(reaction) else { return .unavailable }
            let allowed = astroAllowedFreeReactionKeys(_internal_cachedAvailableReactions(transaction: transaction))
            guard !enabled || allowed.contains(reaction) else { return .unavailable }
            let current = transaction.getPreferencesEntry(key: key)?.get(AstroChatFavoriteReactions.self) ?? AstroChatFavoriteReactions()
            // If Telegram removes/disables a once valid builtin, it stops occupying a favorite slot.
            let cleaned = enabled ? AstroChatFavoriteReactions(current.preferred.filter { allowed.contains($0) }) : current
            guard let updated = cleaned.setting(reaction, enabled: enabled) else { return .limitReached }
            transaction.updatePreferencesEntry(key: key) { _ in
                return updated.preferred.isEmpty ? nil : PreferencesEntry(updated)
            }
            return .saved
        }
    }
}
