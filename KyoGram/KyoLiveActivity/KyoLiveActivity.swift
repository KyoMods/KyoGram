import ActivityKit

@available(iOS 16.1, *)
public struct KyoLiveActivity: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public init() {}
    }

    public init() {}
}

@available(iOS 16.2, *)
public func ensureKyoLiveActivity() {
    guard ActivityAuthorizationInfo().areActivitiesEnabled, Activity<KyoLiveActivity>.activities.isEmpty else { return }
    do {
        _ = try Activity.request(attributes: KyoLiveActivity(), content: ActivityContent(state: KyoLiveActivity.ContentState(), staleDate: nil), pushType: nil)
    } catch {
        print("KyoGram Live Activity failed: \(error)")
    }
}
