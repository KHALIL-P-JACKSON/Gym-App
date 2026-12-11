import Foundation

/// This is a minimum for content, not a breakpoint tied to a device.
enum AdaptiveLayoutPolicy {
    static func usesColumns(
        width: CGFloat,
        regularWidth: Bool,
        accessibilitySize: Bool,
        minimumWidth: CGFloat = 560
    ) -> Bool {
        regularWidth && !accessibilitySize && width.isFinite && width >= minimumWidth
    }
}
