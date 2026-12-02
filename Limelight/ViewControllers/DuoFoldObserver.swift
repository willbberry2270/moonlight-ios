import UIKit

/// Geometry comes from the view's hierarchy, never a device model or pixel table.
@MainActor
@objc final class DuoFoldObserver: NSObject {
    @objc(initWithView:)
    init(view: UIView) {
        super.init()
        if #available(iOS 27.1, *) {
            view.addInteraction(UIHingeInteraction { [weak view] _, _ in
                view?.setNeedsLayout()
            })
        }
    }

    @objc(horizontalDivisionInView:)
    static func horizontalDivision(in view: UIView) -> CGRect {
        if #available(iOS 27.1, *) {
            for region in view.reservedRegions(kind: .division) where region.isActive {
                let frame = region.frame.intersection(view.bounds)
                if !frame.isNull && frame.width > frame.height &&
                    frame.minY > view.bounds.minY && frame.maxY < view.bounds.maxY {
                    return frame
                }
            }
        }
        return .null
    }

    @objc(hasFoldInView:)
    static func hasFold(in view: UIView) -> Bool {
        if #available(iOS 27.1, *) {
            return !view.reservedRegions(kind: .division, options: .includeInactive).isEmpty
        }
        return false
    }
}
