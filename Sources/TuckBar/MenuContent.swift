import StoreKit
import SwiftUI

struct MenuContent: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.requestReview) private var requestReview
    /// The "Cover a single display" row has shown in this opening of the menu. It then stays
    /// until the menu closes, so turning the option off cannot pull the row from under the pointer.
    @State private var coverSingleRowPinned = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            if model.isSnoozing || model.isProtecting { snoozeCard }
            enableRow
            if model.needsAutomation { automationBanner }
            section("Menu bar on tucked displays") { coverCard }
            section("Displays", trailing: "Tag to tuck") { displaysCard }
            footer
        }
        .padding(16)
        .frame(width: 340)
        .onAppear {
            model.refreshAll(); model.recheckPermission()
            coverSingleRowPinned = rowBelongs
            // Opening the menu is the one moment the user is looking at TuckBar, so that is
            // when to ask. A beat later, so the prompt doesn't land on the menu's open.
            if model.reviewDue {
                model.markReviewAsked()
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(600))
                    requestReview()
                }
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(tileStyle)
                    .frame(width: 38, height: 38)
                Image(nsImage: model.statusGlyph)
                    .renderingMode(.template)
                    .foregroundStyle(tileHasColor ? Color.white : Color.secondary)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("TuckBar").font(.headline)
                HStack(spacing: 5) {
                    Circle().fill(statusColor).frame(width: 6, height: 6)
                    Text(statusText)
                        .font(.caption).foregroundStyle(.secondary)
                        .monospacedDigit().lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var tileHasColor: Bool { model.isProtecting || model.isSnoozing }
    private var tileStyle: AnyShapeStyle {
        if model.isProtecting { return AnyShapeStyle(Color.accentColor.gradient) }
        if model.isSnoozing { return AnyShapeStyle(Color.orange.gradient) }
        return AnyShapeStyle(Color.secondary.opacity(0.22))
    }

    private var coverPct: Int { Int((model.coverOpacity * 100).rounded()) }

    private var statusText: String {
        if !model.isEnabled { return "Off · not tucking" }
        if !model.hasTaggedDisplay { return "Nothing tagged yet" }
        if model.isSnoozing { return "Untucked · re-tucks in \(model.snoozeRemainingText)" }
        if model.isProtecting {
            let names = model.protectedDisplaysPresent.map(\.name).joined(separator: ", ")
            if model.usingAutohideFallback { return "Tucked (auto-hide) · \(names)" }
            if model.coverOpacity >= 0.999 { return "Tucked · \(names)" }
            if model.coverOpacity <= 0.001 { return "Tagged · \(names)" }
            return "Dimmed \(coverPct)% · \(names)"
        }
        return "Out and about · \(model.taggedDisplayNames.joined(separator: ", ")) not connected"
    }

    private var statusColor: Color {
        if !model.isEnabled || !model.hasTaggedDisplay { return .secondary }
        if model.isSnoozing { return .orange }
        return model.isProtecting ? .green : .blue
    }

    // MARK: - Snooze ("Untuck")

    @ViewBuilder
    private var snoozeCard: some View {
        if model.isSnoozing {
            HStack(spacing: 10) {
                Image(systemName: "timer").font(.system(size: 16)).foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Menu bar untucked").font(.callout.weight(.medium))
                    Text("Re-tucks in \(model.snoozeRemainingText)")
                        .font(.caption2).foregroundStyle(.secondary).monospacedDigit()
                }
                Spacer(minLength: 6)
                Button("Tuck now") { model.endSnooze() }.controlSize(.small)
            }
            .padding(10)
            .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.orange.opacity(0.3)))
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: "eye").font(.system(size: 16)).foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Need the menu bar?").font(.callout.weight(.medium))
                        Text("Untuck it for a bit, it re-tucks itself.")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                HStack {
                    Picker("", selection: $model.snoozeDurationMinutes) {
                        ForEach(AppModel.snoozeChoices, id: \.self) { Text("\($0) min").tag($0) }
                    }
                    .labelsHidden().pickerStyle(.menu).controlSize(.small).fixedSize()
                    Spacer()
                    Button("Untuck") { model.startSnooze() }
                        .controlSize(.small).buttonStyle(.borderedProminent)
                }
            }
            .padding(10)
            .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.primary.opacity(0.06)))
        }
    }

    // MARK: - Enable

    private var enableRow: some View {
        Toggle(isOn: $model.isEnabled) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Tuck tagged displays").font(.callout.weight(.medium))
                Text("Tuck the menu bar away on a tagged display while it's connected; other monitors keep theirs.")
                    .font(.caption2).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .toggleStyle(.switch).controlSize(.small)
    }

    private var automationBanner: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Allow TuckBar to control System Events")
                .font(.caption2.weight(.semibold)).foregroundStyle(.orange)
            Text("Automation is off, so native auto-hide and hiding the Dock can't apply. Enable TuckBar under Automation → System Events.")
                .font(.caption2).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Open Automation settings…") { model.openAutomationSettings() }
                .controlSize(.small)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    // MARK: - Cover intensity (hide ⟷ dim)

    private var coverCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(coverStateLabel).font(.callout.weight(.medium))
                Spacer()
                Text("\(coverPct)%").font(.caption).monospacedDigit().foregroundStyle(.secondary)
            }
            Slider(value: $model.coverOpacity, in: 0...1)
                .controlSize(.small)
                .tint(.accentColor)
            HStack {
                Text("Off").font(.caption2).foregroundStyle(.tertiary)
                Spacer()
                Text("Dim").font(.caption2).foregroundStyle(.tertiary)
                Spacer()
                Text("Hidden").font(.caption2).foregroundStyle(.tertiary)
            }

            Toggle(isOn: $model.coverUsesWallpaper) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Match desktop wallpaper").font(.callout)
                    Text(model.coverUsesWallpaper ? "Seamless, the bar just disappears" : "Solid black, pixels off for max protection")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch).controlSize(.small)

            if model.needsScreenRecording {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Grant Screen Recording for seamless wallpaper")
                        .font(.caption2.weight(.semibold)).foregroundStyle(.orange)
                    Text("TuckBar reads the wallpaper pixels (the screen isn't recorded). Enable it, then reopen this menu. Until then the cover shows black.")
                        .font(.caption2).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    // A grant belongs to one code signature. After moving between builds
                    // (another copy, a reinstall) the switch can read on while macOS still
                    // refuses this copy, and it does so without asking again.
                    Text("Already on? Remove TuckBar from the list with the minus button, then add it back.")
                        .font(.caption2).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Open Screen Recording settings…") { model.openScreenRecordingSettings() }
                        .controlSize(.small)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            if let reason = model.autohideReason {
                Text(autohideNote(reason))
                    .font(.caption2).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            // Only where it can matter: opened with several displays and the option off, the menu
            // is as it was. Above "Use the full screen": turning this on removes the note above and
            // the rows move up about 36 pt. Below it, that left the pointer on "Also hide the Dock".
            if showsCoverSingleRow {
                Toggle(isOn: $model.coverSingleDisplay) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Cover a single display").font(.callout)
                        // Two lines and the full width in both states, so switching "Use the full
                        // screen" keeps this row's height (to a point) and its switch in place.
                        Text(model.useFullScreen
                             ? "No effect while “Use the full screen” is on."
                             : "With one display, use the cover instead of native auto-hide. Windows stop below the bar.")
                            .font(.caption2).foregroundStyle(.secondary)
                            .lineLimit(2, reservesSpace: true)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .toggleStyle(.switch).controlSize(.small)
                // Also when the row only turns up while the menu is open (a display went away).
                // Not when it is merely left over from the last opening: the menu's view and
                // its state are kept while it is closed, and this runs after the reset above.
                .onAppear { if rowBelongs { coverSingleRowPinned = true } }
            }

            Toggle(isOn: $model.useFullScreen) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Use the full screen").font(.callout)
                    Text("Windows can grow into the menu-bar space. macOS hides the bar on every display to allow it.")
                        .font(.caption2).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .toggleStyle(.switch).controlSize(.small)

            HStack {
                Label("Also hide the Dock", systemImage: "dock.rectangle").font(.callout)
                Spacer()
                Toggle("", isOn: $model.hideDockWhenProtected)
                    .labelsHidden().toggleStyle(.switch).controlSize(.mini)
            }
        }
        .padding(12)
        .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.primary.opacity(0.06)))
        .disabled(!model.isEnabled)
        .opacity(model.isEnabled ? 1 : 0.45)
    }

    private var coverStateLabel: String {
        if model.coverOpacity >= 0.999 { return "Hidden (black)" }
        if model.coverOpacity <= 0.001 { return "Off" }
        return "Dimmed"
    }

    /// One display connected, or the option already on (so it can be turned off again).
    private var rowBelongs: Bool { model.displays.count <= 1 || model.coverSingleDisplay }

    /// That, or the row has already shown in this opening of the menu.
    private var showsCoverSingleRow: Bool { coverSingleRowPinned || rowBelongs }

    /// Why the slider is not in charge right now, and which switches would change that.
    private func autohideNote(_ reason: AutohideReason) -> String {
        switch reason {
        case .singleDisplay:
            return "Only one display connected, so it uses native auto-hide. Turn on “Cover a single display” to use the slider."
        case .fullScreen:
            return "Using native auto-hide so windows can use the space. The slider applies when “Use the full screen” is off."
        case .singleDisplayAndFullScreen:
            // Two lines like the other two, so switching between them moves nothing below.
            return "Using native auto-hide. To use the slider, turn on “Cover a single display” and turn off “Use the full screen”."
        }
    }

    // MARK: - Displays

    private var displaysCard: some View {
        VStack(spacing: 0) {
            if model.displays.isEmpty {
                Text("No displays detected")
                    .font(.callout).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(12)
            }
            ForEach(Array(model.displays.enumerated()), id: \.element.id) { index, display in
                displayRow(display)
                if index != model.displays.count - 1 { Divider().padding(.leading, 44) }
            }
        }
        .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.primary.opacity(0.06)))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func displayRow(_ display: DisplayInfo) -> some View {
        let isProtected = model.isProtected(display.id)
        return HStack(spacing: 11) {
            Image(systemName: isProtected ? "shield.lefthalf.filled" : "display")
                .font(.system(size: 16))
                .foregroundStyle(isProtected ? Color.accentColor : .secondary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(display.name).font(.callout.weight(.medium))
                    if display.isMain { tag("MAIN") }
                }
                Text(display.resolutionText).font(.caption2).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Toggle("", isOn: Binding(
                get: { isProtected },
                set: { _ in model.toggleProtected(display.id) }
            ))
            .labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .background(isProtected ? Color.accentColor.opacity(0.09) : .clear)
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(spacing: 12) {
            Divider()
            HStack {
                Toggle(isOn: $model.launchAtLogin) { Text("Open at login").font(.callout) }
                    .toggleStyle(.switch).controlSize(.mini)
                Spacer()
                Button { model.quit() } label: { Text("Quit") }
                    .controlSize(.small).keyboardShortcut("q")
            }
        }
    }

    // MARK: - Building blocks

    @ViewBuilder
    private func section<Content: View>(_ title: String, trailing: String? = nil,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(title.uppercased()).font(.caption2.weight(.semibold)).kerning(0.5).foregroundStyle(.secondary)
                Spacer()
                if let trailing { Text(trailing).font(.caption2).foregroundStyle(.tertiary) }
            }
            content()
        }
    }

    private func tag(_ text: String) -> some View {
        Text(text).font(.system(size: 8, weight: .bold)).kerning(0.4)
            .padding(.horizontal, 4).padding(.vertical, 1)
            .background(.secondary.opacity(0.2), in: Capsule()).foregroundStyle(.secondary)
    }
}
