import Foundation

/// A one-step adjustment in the app's native message font-size scale.
public enum AstroChatTextScale: String, Codable, CaseIterable {
    case inherit
    case smaller
    case larger

    private static let nativeSizes = [14, 15, 16, 17, 19, 23, 26]

    public func resolvedPointSize(from nativeSize: Int, respectsAccessibilitySize: Bool) -> Int {
        guard self != .inherit, !respectsAccessibilitySize,
              let index = Self.nativeSizes.firstIndex(of: nativeSize) else { return nativeSize }
        let offset = self == .smaller ? -1 : 1
        return Self.nativeSizes[max(0, min(index + offset, Self.nativeSizes.count - 1))]
    }
}
