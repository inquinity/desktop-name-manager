import AppKit
import DesktopNameCore
import SwiftUI

/// Settings › Defaults (spec 017, contracts/app-ui.md): the defaults for new labels, shared with `dnm`. Each choice is
/// saved at once; the controls are the editor's.
struct DefaultsPane: View {
    let model: LabelDefaultsModel
    @State private var customColor = Color(red: 1, green: 0.82, blue: 0.4)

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
                    Spacer()
                    Button("Reset to built-in defaults") { model.reset() }.disabled(!model.canReset)
                }
            }
        }
        .formStyle(.grouped)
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

    private var shownColor: Color {
        if case let .fixed(.custom(red, green, blue)) = model.textColor { return Color(red: red, green: green, blue: blue) }
        return customColor
    }

    private var colorControl: some View {
        HStack {
            Picker("Color", selection: Binding(get: { colorChoice }, set: { choose($0) })) {
                Text("Automatic").tag(ColorChoice.automatic)
                Text("Light").tag(ColorChoice.light)
                Text("Dark").tag(ColorChoice.dark)
                Text("Custom").tag(ColorChoice.custom)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            if colorChoice == .custom {
                ColorPicker("Custom color", selection: Binding(get: { shownColor }, set: { customColor = $0; choose(.custom) }),
                            supportsOpacity: false)
                    .labelsHidden()
            }
        }
    }

    private func choose(_ choice: ColorChoice) {
        switch choice {
        case .automatic: model.setTextColor(.automatic)
        case .light: model.setTextColor(.fixed(.light))
        case .dark: model.setTextColor(.fixed(.dark))
        case .custom:
            let rgb = NSColor(customColor).usingColorSpace(.sRGB) ?? .white
            model.setTextColor(.fixed(.custom(red: Double(rgb.redComponent), green: Double(rgb.greenComponent), blue: Double(rgb.blueComponent))))
        }
    }
}
