import SwiftSignalKit
import TelegramCore

/// Stored in this account's Postbox, which the app and its notification service
/// read through their existing access to the selected store.
public struct AstroNotificationDisplaySettings: Codable {
    public var hideRecipientAccount: Bool

    public init(hideRecipientAccount: Bool) {
        self.hideRecipientAccount = hideRecipientAccount
    }

    public static func hideRecipientAccount(in entry: SharedPreferencesEntry?) -> Bool {
        guard let entry else {
            return false
        }
        // Unexpected data must not expose the account name.
        return entry.get(Self.self)?.hideRecipientAccount ?? true
    }
}

public func astroNotificationDisplaySettings(engine: TelegramEngine) -> Signal<Bool, NoError> {
    return engine.data.subscribe(TelegramEngine.EngineData.Item.Configuration.ApplicationSpecificPreference(key: ApplicationSpecificPreferencesKeys.astroNotificationDisplaySettings))
    |> map(AstroNotificationDisplaySettings.hideRecipientAccount(in:))
}

public func updateAstroNotificationDisplaySettings(engine: TelegramEngine, hideRecipientAccount: Bool) -> Signal<Never, NoError> {
    return engine.preferences.update(id: ApplicationSpecificPreferencesKeys.astroNotificationDisplaySettings) { _ in
        return SharedPreferencesEntry(AstroNotificationDisplaySettings(hideRecipientAccount: hideRecipientAccount))
    }
}
