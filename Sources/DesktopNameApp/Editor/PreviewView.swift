import CoreGraphics
import SwiftUI

/// The live preview: this Desktop's wallpaper with the label as it would be applied (FR-005, research R6).
struct PreviewView: View {
    let image: CGImage?
    let description: String
    /// True while the picture is on its way; a Desktop that cannot be labeled shows an empty frame, not a spinner.
    var loading = true

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                Rectangle().fill(.quaternary).aspectRatio(16 / 10, contentMode: .fit)
                    .overlay { if loading { ProgressView().controlSize(.small) } }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator))
        .accessibilityElement()
        .accessibilityLabel("Preview")
        .accessibilityValue(description)
    }
}
