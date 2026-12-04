import XCTest
@testable import PliwClickCore

final class CustomGestureRecognizerTests: XCTestCase {
    func testSwipeDetectionRespectsSettleWindowAndDirection() {
        let recognizer = CustomGestureRecognizer()
        let rule = GestureRule(
            trigger: GestureTrigger(fingers: 4, kind: .swipeUp),
            action: .builtIn(.missionControl)
        )
        let config = ConfigSnapshot(gestureSwipeThreshold: 0.12, gestureRules: [rule])

        let startTouches = [
            NormalizedTouchPoint(x: 0.30, y: 0.35),
            NormalizedTouchPoint(x: 0.42, y: 0.35),
            NormalizedTouchPoint(x: 0.54, y: 0.35),
            NormalizedTouchPoint(x: 0.66, y: 0.35)
        ]
        XCTAssertNil(recognizer.processFrame(touches: startTouches, timestamp: 1.000, frontmostBundleID: nil, config: config))
        // Still inside 30ms settle window
        let movedEarly = startTouches.map { NormalizedTouchPoint(x: $0.x, y: $0.y + 0.16) }
        XCTAssertNil(recognizer.processFrame(touches: movedEarly, timestamp: 1.015, frontmostBundleID: nil, config: config))

        // After settle window: fires once
        let match = recognizer.processFrame(touches: movedEarly, timestamp: 1.040, frontmostBundleID: nil, config: config)
        XCTAssertEqual(match?.rule.id, rule.id)
        XCTAssertTrue(match?.suppressTapMiddleClick == true)

        // One-shot: does not fire again while fingers remain down
        let movedMore = startTouches.map { NormalizedTouchPoint(x: $0.x, y: $0.y + 0.28) }
        XCTAssertNil(recognizer.processFrame(touches: movedMore, timestamp: 1.080, frontmostBundleID: nil, config: config))
    }

    func testPinchInAndSpreadOutDetection() {
        let recognizer = CustomGestureRecognizer()
        let pinchRule = GestureRule(
            trigger: GestureTrigger(fingers: 4, kind: .pinchIn),
            action: .builtIn(.showDesktop)
        )
        let spreadRule = GestureRule(
            trigger: GestureTrigger(fingers: 4, kind: .spreadOut),
            action: .builtIn(.missionControl)
        )
        let config = ConfigSnapshot(gesturePinchThreshold: 0.06, gestureRules: [pinchRule, spreadRule])

        let wideTouches = [
            NormalizedTouchPoint(x: 0.25, y: 0.50),
            NormalizedTouchPoint(x: 0.75, y: 0.50),
            NormalizedTouchPoint(x: 0.50, y: 0.25),
            NormalizedTouchPoint(x: 0.50, y: 0.75)
        ]
        XCTAssertNil(recognizer.processFrame(touches: wideTouches, timestamp: 2.000, frontmostBundleID: nil, config: config))

        // Pinch inward after settle window
        let tightTouches = [
            NormalizedTouchPoint(x: 0.42, y: 0.50),
            NormalizedTouchPoint(x: 0.58, y: 0.50),
            NormalizedTouchPoint(x: 0.50, y: 0.42),
            NormalizedTouchPoint(x: 0.50, y: 0.58)
        ]
        let pinchMatch = recognizer.processFrame(touches: tightTouches, timestamp: 2.045, frontmostBundleID: nil, config: config)
        XCTAssertEqual(pinchMatch?.rule.id, pinchRule.id)

        // Lift fingers and test spreadOut after cooldown
        XCTAssertNil(recognizer.processFrame(touches: [], timestamp: 2.100, frontmostBundleID: nil, config: config))
        XCTAssertNil(recognizer.processFrame(touches: tightTouches, timestamp: 2.500, frontmostBundleID: nil, config: config))
        let spreadMatch = recognizer.processFrame(touches: wideTouches, timestamp: 2.545, frontmostBundleID: nil, config: config)
        XCTAssertEqual(spreadMatch?.rule.id, spreadRule.id)
    }

    func testAppScopedRuleOverridesGlobalRule() {
        let recognizer = CustomGestureRecognizer()
        let globalRule = GestureRule(
            trigger: GestureTrigger(fingers: 3, kind: .swipeLeft),
            action: .builtIn(.switchTabLeft),
            scopeBundleID: nil
        )
        let safariRule = GestureRule(
            trigger: GestureTrigger(fingers: 3, kind: .swipeLeft),
            action: .builtIn(.browserBack),
            scopeBundleID: "com.apple.Safari",
            scopeAppName: "Safari"
        )

        let resolvedSafari = recognizer.resolveRule(
            for: GestureTrigger(fingers: 3, kind: .swipeLeft),
            frontmostBundleID: "com.apple.Safari",
            rules: [globalRule, safariRule]
        )
        XCTAssertEqual(resolvedSafari?.id, safariRule.id)

        let resolvedOther = recognizer.resolveRule(
            for: GestureTrigger(fingers: 3, kind: .swipeLeft),
            frontmostBundleID: "com.microsoft.VSCode",
            rules: [globalRule, safariRule]
        )
        XCTAssertEqual(resolvedOther?.id, globalRule.id)
    }

    func testGestureRuleCodableRoundTrip() throws {
        let rule = GestureRule(
            isEnabled: true,
            trigger: GestureTrigger(fingers: 5, kind: .tap),
            action: .keyboardShortcut(keyCode: 13, modifiers: 1 << 20, displayLabel: "⌘W"),
            scopeBundleID: "com.google.Chrome",
            scopeAppName: "Google Chrome"
        )
        let data = try JSONEncoder().encode([rule])
        let decoded = try JSONDecoder().decode([GestureRule].self, from: data)
        XCTAssertEqual(decoded, [rule])
    }

    func testSystemGestureSuppressionMatchesConfiguredFingerCountOnly() {
        let recognizer = CustomGestureRecognizer()
        let fiveFingerRule = GestureRule(
            trigger: GestureTrigger(fingers: 5, kind: .swipeUp),
            action: .builtIn(.missionControl)
        )
        let config = ConfigSnapshot(gestureRules: [fiveFingerRule])

        let fourFingers = [
            NormalizedTouchPoint(x: 0.2, y: 0.5),
            NormalizedTouchPoint(x: 0.4, y: 0.5),
            NormalizedTouchPoint(x: 0.6, y: 0.5),
            NormalizedTouchPoint(x: 0.8, y: 0.5)
        ]
        _ = recognizer.processFrame(touches: fourFingers, timestamp: 1.0, frontmostBundleID: nil, config: config)
        XCTAssertFalse(recognizer.shouldSuppressSystemGestures(frontmostBundleID: nil, config: config))

        let fiveFingers = fourFingers + [NormalizedTouchPoint(x: 0.5, y: 0.3)]
        _ = recognizer.processFrame(touches: fiveFingers, timestamp: 1.1, frontmostBundleID: nil, config: config)
        XCTAssertTrue(recognizer.shouldSuppressSystemGestures(frontmostBundleID: nil, config: config))
    }
}
