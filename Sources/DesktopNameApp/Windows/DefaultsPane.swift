import AppKit
import DesktopNameCore
import SwiftUI

/// Settings › Defaults (spec 017, contracts/app-ui.md): the defaults for new labels, shared with `dnm`. Each choice is
/// saved at once; the controls are the editor's.
struct DefaultsPane: View {
    let model: LabelDefaultsModel
    /// Opens Style and Preview to see the defaults on a wallpaper (spec 018); nil where there is no window to open.
    let openStyleAndPreview: (@MainActor () -> Void)?
    /// The color well's color while it is dragged; saved once it has been still for a moment, so a drag in the color
    /// panel does not rewrite the store many times a second.
    @State private var customColor = Color(red: 1, green: 0.82, blue: 0.4)
    @State private var pendingSave: Task<Void, Never>?

    var body: some View {
        Form {
            Section {
                Text("Used for new labels, in the app and by dnm. A label that gets new text keeps its own look.")
                    .foregroundStyle(.secondary)
                LabeledContent("Style") {
                    Picker("Style", selection: Binding(get: { model.style.value }, set: { model.setStyle(Choice($0)) })) {
                        Text("Automatic").tag(Look?.none)
                        ForEach(Look.allCases, id: \.self) { Text($0.rawValue.capitalized).tag(Look?.some($0)) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                LabeledContent("Color") { colorControl }
                LabeledContent("Position") { PositionGrid(selected: model.position) { model.setPosition($0) } }
                LabeledContent("Size") {
                    Picker("Size", selection: Binding(get: { model.size }, set: { model.setSize($0) })) {
                        Text("Small").tag(Size.small)
                        Text("Medium").tag(Size.medium)
                        Text("Large").tag(Size.large)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                PaneMessage(text: model.message)
            }
            Section {
                HStack {
                    if let openStyleAndPreview {
                        Button("Switch to Style and Preview…") { openStyleAndPreview() }
                            .help("See these defaults on this display's wallpaper; Use as Defaults there saves a look you like")
                    }
                    Spacer()
                    Button("Reset to built-in defaults") { model.reset() }.disabled(!model.canReset)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: showStoredColor)
        // Another copy of the app or a reset elsewhere may have changed the store while Settings was in the background.
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            model.reload()
            showStoredColor()
        }
    }

    /// The color well starts on the stored custom color, so leaving Custom and coming back shows it again.
    private func showStoredColor() {
        if case let .fixed(.custom(red, green, blue)) = model.textColor { customColor = Color(red: red, green: green, blue: blue) }
    }

    private enum ColorChoice: Hashable { case automatic, light, dark, custom }

    private var colorChoice: ColorChoice {
        switch model.textColor {
        case .automatic: .automatic
        case .fixed(.light): .light
        case .fixed(.dark): .dark
        case .fixed(.custom): .custom
        }
    }

    private var colorControl: some View {
        HStack {
            Picker("Color", selection: Binding(get: { colorChoice }, set: { pendingSave?.cancel(); choose($0) })) {
                Text("Automatic").tag(ColorChoice.automatic)
                Text("Light").tag(ColorChoice.light)
                Text("Dark").tag(ColorChoice.dark)
                Text("Custom").tag(ColorChoice.custom)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            if colorChoice == .custom {
                ColorPicker("Custom color", selection: Binding(get: { customColor }, set: { customColor = $0; saveSoon() }),
                            supportsOpacity: false)
                    .labelsHidden()
            }
        }
    }

    private func saveSoon() {
        pendingSave?.cancel()
        pendingSave = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            choose(.custom)
        }
    }

    private func choose(_ choice: ColorChoice) {
        switch choice {
        case .automatic: model.setTextColor(.automatic)
        case .light: model.setTextColor(.fixed(.light))
        case .dark: model.setTextColor(.fixed(.dark))
        case .custom:
            let rgb = NSColor(customColor).usingColorSpace(.sRGB) ?? .white
            let color = Choice<TextColor>.fixed(.custom(red: Double(rgb.redComponent), green: Double(rgb.greenComponent), blue: Double(rgb.blueComponent)))
            guard color.spelling != model.textColor.spelling else { return }   // the same #RRGGBB: nothing to save
            model.setTextColor(color)
        }
    }
}
