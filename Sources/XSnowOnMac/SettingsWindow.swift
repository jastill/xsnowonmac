import AppKit
import SwiftUI

/// What the settings window's buttons do.
struct SettingsActions {
    var blowAway: () -> Void
    var sendSanta: () -> Void
    var clearSnow: () -> Void
    var quit: () -> Void
}

struct SettingsView: View {
    @AppStorage(Settings.Key.snowing.rawValue) private var snowing = true
    @AppStorage(Settings.intensityKey) private var intensity = Intensity.medium.rawValue
    @AppStorage(Settings.Number.fallSpeed.rawValue) private var fallSpeed = 1.0
    @AppStorage(Settings.Number.flakeSize.rawValue) private var flakeSize = 1.0

    @AppStorage(Settings.Key.wind.rawValue) private var wind = true
    @AppStorage(Settings.Number.windStrength.rawValue) private var windStrength = 1.0

    @AppStorage(Settings.Key.groundSnow.rawValue) private var groundSnow = true
    @AppStorage(Settings.Number.groundDepth.rawValue) private var groundDepth = 60.0
    @AppStorage(Settings.Key.windowSnow.rawValue) private var windowSnow = true
    @AppStorage(Settings.Number.windowDepth.rawValue) private var windowDepth = 16.0
    @AppStorage(Settings.Key.autoBlow.rawValue) private var autoBlow = false

    @AppStorage(Settings.Key.santa.rawValue) private var santa = true
    @AppStorage(Settings.Number.santaMinutes.rawValue) private var santaMinutes = 1.5
    @AppStorage(Settings.Key.trees.rawValue) private var trees = true
    @AppStorage(Settings.Number.treeSize.rawValue) private var treeSize = 1.0

    @AppStorage(Settings.Key.desktopMode.rawValue) private var desktopMode = false

    let actions: SettingsActions

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("Snowfall") {
                    Toggle("Snowing", isOn: $snowing)
                    Picker("Amount", selection: $intensity) {
                        ForEach(Intensity.allCases, id: \.rawValue) { Text($0.title).tag($0.rawValue) }
                    }
                    slider("Fall speed", $fallSpeed, 0.3...3) { String(format: "%.1f×", $0) }
                    slider("Flake size", $flakeSize, 0.5...2.5) { String(format: "%.1f×", $0) }
                }
                Section("Wind") {
                    Toggle("Wind and gusts", isOn: $wind)
                    slider("Strength", $windStrength, 0...3) { String(format: "%.1f×", $0) }
                }
                Section("Piling up") {
                    Toggle("Snow on the ground", isOn: $groundSnow)
                    slider("Ground depth", $groundDepth, 10...600) { "\(Int($0)) pt" }
                    Toggle("Snow on windows", isOn: $windowSnow)
                    slider("Window depth", $windowDepth, 4...60) { "\(Int($0)) pt" }
                    Toggle("Blow away automatically when the ground is full", isOn: $autoBlow)
                }
                Section("Scenery") {
                    Toggle("Santa", isOn: $santa)
                    slider("Visits about every", $santaMinutes, 0.25...10) { String(format: "%.1f min", $0) }
                    Toggle("Trees", isOn: $trees)
                    slider("Tree size", $treeSize, 0.3...2.5) { String(format: "%.1f×", $0) }
                }
                Section("Where it snows") {
                    Toggle("Behind windows (desktop mode)", isOn: $desktopMode)
                }
                Section {
                    Text("Shortcuts: ⌃⌥⌘B blows the snow away, ⌃⌥⌘S opens this window. Opening the app again also brings this window back.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)

            HStack {
                Button("Blow Snow Away", action: actions.blowAway)
                    .keyboardShortcut(.defaultAction)
                Button("Send Santa", action: actions.sendSanta)
                Button("Clear Snow", action: actions.clearSnow)
                Spacer()
                Button("Defaults") { Settings.shared.resetNumbers() }
                Button("Quit", action: actions.quit)
            }
            .padding(12)
        }
        .frame(width: 500, height: 680)
    }

    private func slider(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>,
                        format: @escaping (Double) -> String) -> some View {
        LabeledContent(title) {
            HStack {
                Slider(value: value, in: range)
                Text(format(value.wrappedValue))
                    .monospacedDigit()
                    .frame(width: 64, alignment: .trailing)
            }
        }
    }
}

final class SettingsWindowController {
    private var window: NSWindow?
    private let actions: SettingsActions

    init(actions: SettingsActions) {
        self.actions = actions
    }

    func show() {
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 680),
                             styleMask: [.titled, .closable, .miniaturizable],
                             backing: .buffered, defer: false)
            w.title = "XSnowOnMac Settings"
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: SettingsView(actions: actions))
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
