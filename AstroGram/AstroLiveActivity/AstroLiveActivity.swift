import ActivityKit

@available(iOS 16.1, *)
public struct AstroLiveActivity: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public init() {}
    }

    public init() {}
}

@available(iOS 16.2, *)
public func ensureAstroLiveActivity() {
    guard ActivityAuthorizationInfo().areActivitiesEnabled, Activity<AstroLiveActivity>.activities.isEmpty else { return }
    do {
        _ = try Activity.request(attributes: AstroLiveActivity(), content: ActivityContent(state: AstroLiveActivity.ContentState(), staleDate: nil), pushType: nil)
    } catch {
        print("AstroGram Live Activity failed: \(error)")
    }
}
