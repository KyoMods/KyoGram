import Foundation

public enum AstroChatOption: Int, CaseIterable {
    case fadeDeletedHistory = 522
    case confirmStickers = 526
    case confirmGIFs = 527
    case hideGreetingSticker = 528
    case hideSponsoredMessages = 529
    case doubleTapToEditOwnText = 531
    case hideRecordingButton = 533
    case hideSendAsButton = 534
    case disableNextChannel = 537
    case disableNextTopic = 538
    case timestampSeconds = 539
    case exactViewCounts = 545
}

/// Device-local presentation preferences, scoped to the currently selected Telegram account.
public struct AstroChatOptions {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private func key(_ option: AstroChatOption, accountId: Int64) -> String {
        return "AstroGram.ChatOptions.\(accountId).\(option.rawValue)"
    }

    public func contains(_ option: AstroChatOption, accountId: Int64) -> Bool {
        return self.defaults.bool(forKey: self.key(option, accountId: accountId))
    }

    public func set(_ option: AstroChatOption, enabled: Bool, accountId: Int64) {
        let key = self.key(option, accountId: accountId)
        if enabled {
            self.defaults.set(true, forKey: key)
        } else {
            self.defaults.removeObject(forKey: key)
        }
    }

    public func enabledOptions(accountId: Int64) -> Set<AstroChatOption> {
        return Set(AstroChatOption.allCases.filter { self.contains($0, accountId: accountId) })
    }

    public func permitsNextUnreadNavigation(isTopic: Bool, accountId: Int64) -> Bool {
        return !self.contains(isTopic ? .disableNextTopic : .disableNextChannel, accountId: accountId)
    }
}
