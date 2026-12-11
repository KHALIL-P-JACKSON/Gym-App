import SwiftUI

/// One layout identity across resizes: controls and their focus bindings stay mounted.
struct AdaptiveColumns: Layout {
    var allowsColumns: Bool
    var minimumWidth: CGFloat = 560
    var leadingFraction: CGFloat = 0.52
    var spacing: CGFloat = 16

    private func widths(for width: CGFloat, count: Int) -> (CGFloat, CGFloat?) {
        guard count == 2, AdaptiveLayoutPolicy.usesColumns(
            width: width, regularWidth: allowsColumns, accessibilitySize: false, minimumWidth: minimumWidth
        ) else { return (width, nil) }
        let available = max(0, width - spacing)
        let leading = available * leadingFraction
        return (leading, available - leading)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let intrinsicWidth = { subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0 }
        let width = max(0, proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? intrinsicWidth())
        let (leading, trailing) = widths(for: width, count: subviews.count)
        let heights = subviews.enumerated().map { index, subview in
            subview.sizeThatFits(ProposedViewSize(width: index == 1 ? trailing ?? leading : leading, height: nil)).height
        }
        let height = trailing == nil
            ? heights.reduce(0, +) + CGFloat(max(0, heights.count - 1)) * spacing
            : heights.max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (leading, trailing) = widths(for: bounds.width, count: subviews.count)
        var y = bounds.minY
        for (index, subview) in subviews.enumerated() {
            let isTrailing = index == 1 && trailing != nil
            let childProposal = ProposedViewSize(width: isTrailing ? trailing : leading, height: nil)
            let x = isTrailing ? bounds.minX + leading + spacing : bounds.minX
            subview.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: childProposal)
            if trailing == nil {
                y += subview.sizeThatFits(childProposal).height + spacing
            }
        }
    }
}

struct AdaptivePair<Leading: View, Trailing: View>: View {
    @Environment(\.horizontalSizeClass) private var widthClass
    @Environment(\.dynamicTypeSize) private var typeSize

    var minimumWidth: CGFloat = 560
    var leadingFraction: CGFloat = 0.52
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        AdaptiveColumns(
            allowsColumns: widthClass == .regular && !typeSize.isAccessibilitySize,
            minimumWidth: minimumWidth,
            leadingFraction: leadingFraction
        ) {
            leading()
            trailing()
        }
    }
}
