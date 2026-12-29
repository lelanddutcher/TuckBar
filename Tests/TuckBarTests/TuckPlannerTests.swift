import XCTest
@testable import TuckBar

final class TuckPlannerTests: XCTestCase {
    private func mode(enabled: Bool = true, snoozing: Bool = false, tagged: Int = 1,
                      displays: Int = 2, fullScreen: Bool = false,
                      coverSingle: Bool = false) -> TuckMode {
        TuckPlanner.mode(enabled: enabled, snoozing: snoozing, taggedDisplaysPresent: tagged,
                         displayCount: displays, useFullScreen: fullScreen,
                         coverSingleDisplay: coverSingle)
    }

    func testOffWhenDisabledSnoozingOrNothingTagged() {
        XCTAssertEqual(mode(enabled: false), .off)
        XCTAssertEqual(mode(snoozing: true), .off)
        XCTAssertEqual(mode(tagged: 0), .off)
        XCTAssertEqual(mode(enabled: false, fullScreen: true), .off)
        XCTAssertEqual(mode(snoozing: true, fullScreen: true), .off)
    }

    /// "Cover a single display" never tucks on its own.
    func testCoverSingleDisplayDoesNotOverrideOff() {
        XCTAssertEqual(mode(enabled: false, displays: 1, coverSingle: true), .off)
        XCTAssertEqual(mode(snoozing: true, displays: 1, coverSingle: true), .off)
        // The only connected display is not a tagged one.
        XCTAssertEqual(mode(tagged: 0, displays: 1, coverSingle: true), .off)
        // No display at all (lid closed, nothing plugged in).
        XCTAssertEqual(mode(tagged: 0, displays: 0, coverSingle: true), .off)
        XCTAssertEqual(mode(enabled: false, displays: 1, fullScreen: true, coverSingle: true), .off)
    }

    /// v0.1 behavior is unchanged when the newer settings are off.
    func testMultiDisplayDefaultsToPerDisplayCover() {
        XCTAssertEqual(mode(displays: 2), .cover)
        XCTAssertEqual(mode(tagged: 2, displays: 3), .cover)
        // Every display tagged: still the cover, on each of them.
        XCTAssertEqual(mode(tagged: 2, displays: 2), .cover)
    }

    /// The default with one display.
    func testSingleDisplayDefaultsToNativeAutohide() {
        XCTAssertEqual(mode(displays: 1), .nativeAutohide)
        XCTAssertEqual(mode(displays: 1, fullScreen: true), .nativeAutohide)
    }

    /// Issue #12: one display, user wants the cover instead of native auto-hide.
    func testCoverSingleDisplayCoversTheOnlyDisplay() {
        XCTAssertEqual(mode(displays: 1, coverSingle: true), .cover)
    }

    /// "Use the full screen" needs native auto-hide, so it wins over the cover.
    func testUseFullScreenWinsOverCoverSingleDisplay() {
        XCTAssertEqual(mode(displays: 1, fullScreen: true, coverSingle: true), .nativeAutohide)
        XCTAssertEqual(mode(displays: 2, fullScreen: true, coverSingle: true), .nativeAutohide)
        XCTAssertEqual(mode(tagged: 1, displays: 3, fullScreen: true, coverSingle: true), .nativeAutohide)
    }

    func testCoverSingleDisplayChangesNothingWithSeveralDisplays() {
        XCTAssertEqual(mode(displays: 2, coverSingle: true), .cover)
        XCTAssertEqual(mode(tagged: 2, displays: 2, coverSingle: true), .cover)
        XCTAssertEqual(mode(tagged: 2, displays: 3, coverSingle: true), .cover)
    }

    /// Issue #1: MacBook + external monitor, user wants windows in the strip.
    func testUseFullScreenSwitchesMultiDisplayToNativeAutohide() {
        XCTAssertEqual(mode(displays: 2, fullScreen: true), .nativeAutohide)
        XCTAssertEqual(mode(tagged: 1, displays: 3, fullScreen: true), .nativeAutohide)
    }

    // MARK: The whole matrix

    /// enabled x snoozing x tagged 0...3 x displays 0...3 x full screen. AppModel never has
    /// more tagged displays present than displays, but the planner does not rely on that.
    private func forEveryInput(_ body: (_ enabled: Bool, _ snoozing: Bool, _ tagged: Int,
                                        _ displays: Int, _ fullScreen: Bool, _ label: String) -> Void) {
        for enabled in [true, false] {
            for snoozing in [false, true] {
                for tagged in 0...3 {
                    for displays in 0...3 {
                        for fullScreen in [false, true] {
                            body(enabled, snoozing, tagged, displays, fullScreen,
                                 "enabled \(enabled), snoozing \(snoozing), tagged \(tagged), "
                                 + "displays \(displays), fullScreen \(fullScreen)")
                        }
                    }
                }
            }
        }
    }

    /// The rule as shipped in 0.2.0, kept as the reference for "nothing changes by default".
    private func modeBeforeCoverSingleDisplay(enabled: Bool, snoozing: Bool, tagged: Int,
                                              displays: Int, fullScreen: Bool) -> TuckMode {
        guard enabled, !snoozing, tagged > 0 else { return .off }
        if displays <= 1 || fullScreen { return .nativeAutohide }
        return .cover
    }

    func testSettingOffMatchesTheOldRuleForEveryInput() {
        forEveryInput { enabled, snoozing, tagged, displays, fullScreen, label in
            XCTAssertEqual(
                mode(enabled: enabled, snoozing: snoozing, tagged: tagged, displays: displays,
                     fullScreen: fullScreen, coverSingle: false),
                modeBeforeCoverSingleDisplay(enabled: enabled, snoozing: snoozing, tagged: tagged,
                                             displays: displays, fullScreen: fullScreen),
                label)
        }
    }

    /// Turning the setting on changes exactly one case: tucking, one display, full screen off.
    func testSettingOnOnlyChangesTheSingleDisplayCase() {
        forEveryInput { enabled, snoozing, tagged, displays, fullScreen, label in
            let off = mode(enabled: enabled, snoozing: snoozing, tagged: tagged, displays: displays,
                           fullScreen: fullScreen, coverSingle: false)
            let on = mode(enabled: enabled, snoozing: snoozing, tagged: tagged, displays: displays,
                          fullScreen: fullScreen, coverSingle: true)
            let tucking = enabled && !snoozing && tagged > 0
            if tucking && displays <= 1 && !fullScreen {
                XCTAssertEqual(off, .nativeAutohide, label)
                XCTAssertEqual(on, .cover, label)
            } else {
                XCTAssertEqual(on, off, label)
            }
        }
    }

    // MARK: Why native auto-hide (the note under the slider)

    private func reason(enabled: Bool = true, snoozing: Bool = false, tagged: Int = 1,
                        displays: Int = 1, fullScreen: Bool = false,
                        coverSingle: Bool = false) -> AutohideReason? {
        TuckPlanner.autohideReason(
            mode: mode(enabled: enabled, snoozing: snoozing, tagged: tagged, displays: displays,
                       fullScreen: fullScreen, coverSingle: coverSingle),
            displayCount: displays, useFullScreen: fullScreen, coverSingleDisplay: coverSingle)
    }

    func testReasonIsTheSingleDisplayByDefault() {
        XCTAssertEqual(reason(displays: 1), .singleDisplay)
    }

    func testReasonIsFullScreenWhenThatIsAllThatKeepsTheCoverAway() {
        XCTAssertEqual(reason(displays: 2, fullScreen: true), .fullScreen)
        XCTAssertEqual(reason(displays: 3, fullScreen: true), .fullScreen)
        XCTAssertEqual(reason(displays: 2, fullScreen: true, coverSingle: true), .fullScreen)
        XCTAssertEqual(reason(displays: 3, fullScreen: true, coverSingle: true), .fullScreen)
        // One display with the cover asked for: "Use the full screen" is all that is left.
        XCTAssertEqual(reason(displays: 1, fullScreen: true, coverSingle: true), .fullScreen)
    }

    /// One display, "Use the full screen" on, cover not asked for: either switch alone
    /// changes nothing, so the note has to name both.
    func testReasonNamesBothWhenBothKeepTheCoverAway() {
        XCTAssertEqual(reason(displays: 1, fullScreen: true), .singleDisplayAndFullScreen)
    }

    func testNoReasonWhenCoveringOrOff() {
        XCTAssertNil(reason(displays: 2))
        XCTAssertNil(reason(displays: 1, coverSingle: true))
        XCTAssertNil(reason(enabled: false, displays: 1))
        XCTAssertNil(reason(snoozing: true, displays: 1, fullScreen: true))
        XCTAssertNil(reason(tagged: 0, displays: 1))
    }

    /// There is a note exactly when native auto-hide is in use.
    func testReasonExistsExactlyForNativeAutohide() {
        forEveryInput { enabled, snoozing, tagged, displays, fullScreen, label in
            for coverSingle in [false, true] {
                let m = mode(enabled: enabled, snoozing: snoozing, tagged: tagged, displays: displays,
                             fullScreen: fullScreen, coverSingle: coverSingle)
                let r = reason(enabled: enabled, snoozing: snoozing, tagged: tagged, displays: displays,
                               fullScreen: fullScreen, coverSingle: coverSingle)
                XCTAssertEqual(r != nil, m == .nativeAutohide, "\(label), coverSingle \(coverSingle)")
            }
        }
    }

    /// The note names the switches to flip. Flipping exactly those must bring the cover, and
    /// where it names two, neither is enough alone.
    func testFollowingTheNoteBringsTheCover() {
        forEveryInput { enabled, snoozing, tagged, displays, fullScreen, label in
            for coverSingle in [false, true] {
                let label = "\(label), coverSingle \(coverSingle)"
                guard let r = reason(enabled: enabled, snoozing: snoozing, tagged: tagged, displays: displays,
                                     fullScreen: fullScreen, coverSingle: coverSingle) else { continue }
                func after(fullScreen: Bool, coverSingle: Bool) -> TuckMode {
                    mode(enabled: enabled, snoozing: snoozing, tagged: tagged, displays: displays,
                         fullScreen: fullScreen, coverSingle: coverSingle)
                }
                switch r {
                case .singleDisplay:
                    XCTAssertEqual(after(fullScreen: fullScreen, coverSingle: true), .cover, label)
                case .fullScreen:
                    XCTAssertEqual(after(fullScreen: false, coverSingle: coverSingle), .cover, label)
                case .singleDisplayAndFullScreen:
                    XCTAssertEqual(after(fullScreen: false, coverSingle: true), .cover, label)
                    XCTAssertEqual(after(fullScreen: fullScreen, coverSingle: true), .nativeAutohide, label)
                    XCTAssertEqual(after(fullScreen: false, coverSingle: coverSingle), .nativeAutohide, label)
                }
            }
        }
    }
}
