import Foundation

public struct CustomGestureMatch: Equatable, Sendable {
    public let rule: GestureRule
    public let suppressTapMiddleClick: Bool

    public init(rule: GestureRule, suppressTapMiddleClick: Bool) {
        self.rule = rule
        self.suppressTapMiddleClick = suppressTapMiddleClick
    }
}

/// Pure, deterministic state machine for arbitrary-finger trackpad gestures
/// (Swipe Up/Down/Left/Right, Pinch In, Spread Out, and Multi-Finger Tap).
public final class CustomGestureRecognizer {
    private var activeFingerCount: Int = 0
    private var fingerCountSettleTime: TimeInterval = 0
    private var touchStartTime: TimeInterval?
    private var anchorCentroid: SIMD2<Float>?
    private var lastCentroid: SIMD2<Float> = .zero
    private var anchorMeanRadius: Float?
    private var maxFingersSeen: Int = 0
    private var didFireContinuous: Bool = false
    private var lastFireTime: TimeInterval = 0

    private let settleWindowSec: TimeInterval = 0.030
    private let cooldownSec: TimeInterval = 0.35

    public init() {}

    public func reset() {
        activeFingerCount = 0
        fingerCountSettleTime = 0
        touchStartTime = nil
        anchorCentroid = nil
        lastCentroid = .zero
        anchorMeanRadius = nil
        maxFingersSeen = 0
        didFireContinuous = false
    }

    public func processFrame(
        touches: [NormalizedTouchPoint],
        timestamp: TimeInterval,
        frontmostBundleID: String?,
        config: ConfigSnapshot
    ) -> CustomGestureMatch? {
        guard config.isEnabled, config.customGesturesEnabled, !config.gestureRules.isEmpty else {
            reset()
            return nil
        }

        // Same palm rejection margin as TapGestureRecognizer
        let margin = max(0, min(0.25, config.palmRejectionMargin))
        let validTouches: [NormalizedTouchPoint] = margin > 0
            ? touches.filter { $0.x >= margin && $0.x <= (1.0 - margin) }
            : touches

        let nFingers = validTouches.count

        // All fingers lifted -> evaluate tap rules if no swipe/pinch fired during this touch
        if nFingers == 0 {
            defer { reset() }
            guard !didFireContinuous,
                  let start = touchStartTime,
                  let anchor = anchorCentroid,
                  maxFingersSeen > 0,
                  (timestamp - start) <= config.maxTapDurationSec,
                  (timestamp - lastFireTime) >= cooldownSec else {
                return nil
            }

            let delta = abs(anchor.x - lastCentroid.x) + abs(anchor.y - lastCentroid.y)
            guard delta < config.maxTapDistance else { return nil }

            let trigger = GestureTrigger(fingers: maxFingersSeen, kind: .tap)
            if let rule = resolveRule(for: trigger, frontmostBundleID: frontmostBundleID, rules: config.gestureRules) {
                lastFireTime = timestamp
                return CustomGestureMatch(rule: rule, suppressTapMiddleClick: true)
            }
            return nil
        }

        if touchStartTime == nil {
            touchStartTime = timestamp
            didFireContinuous = false
            maxFingersSeen = nFingers
        } else {
            maxFingersSeen = max(maxFingersSeen, nFingers)
        }

        // Compute centroid and mean radial spread from centroid
        var sum = SIMD2<Float>.zero
        for t in validTouches {
            sum += SIMD2<Float>(t.x, t.y)
        }
        let centroid = sum / Float(nFingers)
        lastCentroid = centroid

        var radiusSum: Float = 0
        if nFingers >= 2 {
            for t in validTouches {
                let d = SIMD2<Float>(t.x, t.y) - centroid
                radiusSum += sqrt(d.x * d.x + d.y * d.y)
            }
        }
        let meanRadius = nFingers >= 2 ? (radiusSum / Float(nFingers)) : 0

        // Finger count changed -> restart settle window & anchor
        if nFingers != activeFingerCount {
            activeFingerCount = nFingers
            fingerCountSettleTime = timestamp
            anchorCentroid = centroid
            anchorMeanRadius = nFingers >= 2 ? meanRadius : nil
            return nil
        }

        guard !didFireContinuous else { return nil }
        guard (timestamp - fingerCountSettleTime) >= settleWindowSec else { return nil }
        guard (timestamp - lastFireTime) >= cooldownSec else { return nil }
        guard let anchor = anchorCentroid else {
            anchorCentroid = centroid
            anchorMeanRadius = nFingers >= 2 ? meanRadius : nil
            return nil
        }

        // 1. Check Pinch In / Spread Out (requires >= 2 fingers and an active matching rule)
        if nFingers >= 2, let baseR = anchorMeanRadius {
            let deltaR = meanRadius - baseR
            let pinchThreshold = Float(max(0.03, min(0.25, config.gesturePinchThreshold)))
            if deltaR <= -pinchThreshold {
                let trigger = GestureTrigger(fingers: nFingers, kind: .pinchIn)
                if let rule = resolveRule(for: trigger, frontmostBundleID: frontmostBundleID, rules: config.gestureRules) {
                    didFireContinuous = true
                    lastFireTime = timestamp
                    return CustomGestureMatch(rule: rule, suppressTapMiddleClick: true)
                }
            } else if deltaR >= pinchThreshold {
                let trigger = GestureTrigger(fingers: nFingers, kind: .spreadOut)
                if let rule = resolveRule(for: trigger, frontmostBundleID: frontmostBundleID, rules: config.gestureRules) {
                    didFireContinuous = true
                    lastFireTime = timestamp
                    return CustomGestureMatch(rule: rule, suppressTapMiddleClick: true)
                }
            }
        }

        // 2. Check Directional Swipes (normalized Trackpad: +x = right, +y = up)
        let dx = centroid.x - anchor.x
        let dy = centroid.y - anchor.y
        let absX = abs(dx)
        let absY = abs(dy)
        let swipeThreshold = Float(max(0.05, min(0.40, config.gestureSwipeThreshold)))

        var detectedSwipe: GestureKind?
        if absX >= swipeThreshold && absX >= absY * 1.45 {
            detectedSwipe = dx > 0 ? .swipeRight : .swipeLeft
        } else if absY >= swipeThreshold && absY >= absX * 1.45 {
            detectedSwipe = dy > 0 ? .swipeUp : .swipeDown
        }

        if let swipeKind = detectedSwipe {
            let trigger = GestureTrigger(fingers: nFingers, kind: swipeKind)
            if let rule = resolveRule(for: trigger, frontmostBundleID: frontmostBundleID, rules: config.gestureRules) {
                didFireContinuous = true
                lastFireTime = timestamp
                return CustomGestureMatch(rule: rule, suppressTapMiddleClick: true)
            }
        }

        return nil
    }

    /// Returns true when the current settled/active finger count has at least one matching enabled custom rule
    /// (so system gestures should be suppressed), and false otherwise (so macOS 4-finger gestures pass through).
    public func shouldSuppressSystemGestures(
        frontmostBundleID: String?,
        config: ConfigSnapshot
    ) -> Bool {
        guard config.isEnabled, config.customGesturesEnabled, activeFingerCount > 0 else {
            return false
        }
        let normalizedFront = frontmostBundleID?.lowercased()
        return config.gestureRules.contains { rule in
            guard rule.isEnabled, rule.trigger.fingers == activeFingerCount else { return false }
            if let scope = rule.scopeBundleID?.lowercased(), !scope.isEmpty {
                return scope == normalizedFront
            }
            return true
        }
    }

    /// Resolves enabled rule for trigger, prioritizing app-specific rule over global rule.
    public func resolveRule(
        for trigger: GestureTrigger,
        frontmostBundleID: String?,
        rules: [GestureRule]
    ) -> GestureRule? {
        let normalizedFront = frontmostBundleID?.lowercased()
        var globalMatch: GestureRule?

        for rule in rules where rule.isEnabled && rule.trigger == trigger {
            if let scope = rule.scopeBundleID?.lowercased(), !scope.isEmpty {
                if scope == normalizedFront {
                    return rule
                }
            } else if globalMatch == nil {
                globalMatch = rule
            }
        }
        return globalMatch
    }
}
