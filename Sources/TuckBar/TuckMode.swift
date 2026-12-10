/// How TuckBar tucks the menu bar right now.
enum TuckMode: Equatable, Sendable {
    /// Not tucking: bars shown, nothing covered.
    case off
    /// Per-display overlay on the tagged display(s). Other monitors keep their bar, but the
    /// real bar still reserves its strip, so windows stop below it.
    case cover
    /// macOS's own "Automatically hide and show the menu bar". Windows can use the strip,
    /// but it applies to every display (macOS has no per-display switch).
    case nativeAutohide
}

/// Why the planner picked native auto-hide, i.e. which switches would bring the cover back.
/// Drives the note under the slider.
enum AutohideReason: Equatable, Sendable {
    /// The tagged display is the only one connected, and "Cover a single display" is off.
    case singleDisplay
    /// "Use the full screen" is on, and turning it off would bring the cover back.
    case fullScreen
    /// One display without "Cover a single display", and "Use the full screen" on: neither
    /// switch brings the cover back on its own.
    case singleDisplayAndFullScreen
}

/// Pure decision, kept separate from AppModel so it can be unit-tested.
enum TuckPlanner {
    /// - Parameters:
    ///   - useFullScreen: the user prefers usable space over per-display hiding (issue #1 / #5).
    ///   - coverSingleDisplay: the user wants the overlay even when the tagged display is the
    ///     only one connected (issue #12). No effect while `useFullScreen` is on.
    static func mode(enabled: Bool, snoozing: Bool, taggedDisplaysPresent: Int,
                     displayCount: Int, useFullScreen: Bool, coverSingleDisplay: Bool) -> TuckMode {
        guard enabled, !snoozing, taggedDisplaysPresent > 0 else { return .off }
        // Only native auto-hide frees the strip, so "Use the full screen" wins.
        if useFullScreen { return .nativeAutohide }
        // A single display has no other bar to keep, so it uses native auto-hide unless the
        // user asked for the overlay there too. The overlay steps aside on hover and passes
        // clicks through, so the pointer can reach the bar either way.
        if displayCount <= 1 && !coverSingleDisplay { return .nativeAutohide }
        return .cover
    }

    /// `nil` unless `mode` is native auto-hide. Takes the same settings `mode` was planned from.
    static func autohideReason(mode: TuckMode, displayCount: Int, useFullScreen: Bool,
                               coverSingleDisplay: Bool) -> AutohideReason? {
        guard mode == .nativeAutohide else { return nil }
        guard displayCount <= 1 && !coverSingleDisplay else { return .fullScreen }
        return useFullScreen ? .singleDisplayAndFullScreen : .singleDisplay
    }
}
