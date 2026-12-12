import AppKit
import CoreGraphics
import Foundation
import Testing
@testable import DesktopNameCore
import DNMTestSupport

@Suite struct PainterTests {
    let geometry = DisplayGeometry(pointWidth: 800, pointHeight: 500, scale: 1, insetTop: 30, insetLeft: 0, insetBottom: 60, insetRight: 0)

    func screen(_ geometry: DisplayGeometry) -> CGRect { CGRect(x: 0, y: 0, width: geometry.pointWidth, height: geometry.pointHeight) }

    @Test(arguments: Position.allCases)
    func everyPositionKeepsTheBoxOnScreenClearOfTheMenuBarAndDock(_ position: Position) {
        for look in Look.allCases {
            let layout = Painter.layout(text: "Status Report", position: position, size: .large, geometry: geometry, look: look)
            #expect(screen(geometry).contains(layout.box), "\(position) \(look): \(layout.box)")
            #expect(layout.box.minY >= geometry.insetBottom - 0.5)
            #expect(layout.box.maxY <= geometry.pointHeight - geometry.insetTop + 0.5)
        }
    }

    @Test func aThirtyCharacterLabelAtLargeStaysOnTheSmallestDisplay() throws {
        let tiny = DisplayGeometry(pointWidth: 160, pointHeight: 600, scale: 1, insetTop: 24, insetBottom: 20)   // narrow: the text cannot fit at full size
        let text = String(repeating: "W", count: 30)
        _ = try LabelText(text)   // exactly at the limit is accepted
        let layout = Painter.layout(text: text, position: .bottomRight, size: .large, geometry: tiny, look: .frosted)
        #expect(screen(tiny).contains(layout.box))
        #expect(layout.font.pointSize < tiny.pointHeight * Painter.heightFraction(for: .large))   // scaled down to fit
    }

    @Test func emojiDrawWithoutClipping() throws {
        let backdrop = SyntheticImages.midGray()
        let text = try LabelText("Mail ✉️ 🎉")
        let result = try LabelRenderer.render(backdrop: backdrop, text: text, options: LabelOptions(look: .plain, textColor: .light), geometry: geometry)
        let layout = Painter.layout(text: text.value, position: .bottomLeft, size: .medium, geometry: geometry, look: .plain)

        // The measured text fits inside its rectangle, and something was drawn there.
        let measured = NSAttributedString(string: text.value, attributes: Painter.textAttributes(font: layout.font, alignment: layout.alignment)).size()
        #expect(measured.width <= layout.textRect.width + 2)
        #expect(measured.height <= layout.textRect.height + 2)
        #expect(try Self.differs(result.image, from: backdrop, inside: layout.box, geometry: geometry))
        // Nothing was drawn far from the label.
        let farAway = CGRect(x: 400, y: 300, width: 300, height: 150)
        #expect(try !Self.differs(result.image, from: backdrop, inside: farAway, geometry: geometry))
    }

    /// True if any pixel inside `rect` (points, origin bottom-left) differs between the two images.
    static func differs(_ a: CGImage, from b: CGImage, inside rect: CGRect, geometry: DisplayGeometry) throws -> Bool {
        func bytes(_ image: CGImage) -> [UInt8] {
            var data = [UInt8](repeating: 0, count: image.width * image.height * 4)
            data.withUnsafeMutableBytes { buffer in
                CGContext(data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
                    .draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            }
            return data
        }
        let first = bytes(a), second = bytes(b), height = a.height, width = a.width
        let scale = CGFloat(geometry.scale)
        for pixelY in Int(rect.minY * scale)..<min(height, Int((rect.maxY * scale).rounded(.up))) {
            for pixelX in Int(rect.minX * scale)..<min(width, Int((rect.maxX * scale).rounded(.up))) {
                let offset = ((height - 1 - pixelY) * width + pixelX) * 4
                if abs(Int(first[offset]) - Int(second[offset])) > 3 { return true }
            }
        }
        return false
    }
}

/// Spec 016 (research R6, SC-002): the six positions that existed before the middle row are placed exactly as in 0.5.x.
/// The expected origins are 0.5.x's placement rules written out here, applied to the box size the painter measures, so
/// the check does not depend on the system font's metrics.
@Suite struct ExistingPositionsTests {
    static let geometries: [(name: String, geometry: DisplayGeometry)] = [
        ("menu bar, no Dock", DisplayGeometry(pointWidth: 1440, pointHeight: 900, scale: 2, insetTop: 24)),
        ("bottom Dock", DisplayGeometry(pointWidth: 1440, pointHeight: 900, scale: 2, insetTop: 24, insetBottom: 70)),
        ("left Dock", DisplayGeometry(pointWidth: 1440, pointHeight: 900, scale: 2, insetTop: 24, insetLeft: 70)),
        ("hidden menu bar", DisplayGeometry(pointWidth: 1440, pointHeight: 900, scale: 2, insetTop: 0, insetBottom: 70)),
    ]
    static let existing: [Position] = [.topLeft, .top, .topRight, .bottomLeft, .bottom, .bottomRight]

    /// 0.5.x's rule: the box's origin for `position`, given its size.
    static func expectedOrigin(_ position: Position, box: CGSize, geometry g: DisplayGeometry) -> CGPoint {
        let width = CGFloat(g.pointWidth), height = CGFloat(g.pointHeight)
        let margin = height * 0.035
        let left = CGFloat(g.insetLeft) + margin
        let right = width - CGFloat(g.insetRight) - margin - box.width
        let bottom = CGFloat(g.insetBottom) + margin
        let top = height - max(CGFloat(g.insetTop), 40) - margin - box.height
        let middle = (width - box.width) / 2
        let origin: CGPoint = switch position {
        case .topLeft: CGPoint(x: left, y: top)
        case .top: CGPoint(x: middle, y: top)
        case .topRight: CGPoint(x: right, y: top)
        case .bottomLeft: CGPoint(x: left, y: bottom)
        case .bottom: CGPoint(x: middle, y: bottom)
        case .bottomRight: CGPoint(x: right, y: bottom)
        default: CGPoint(x: -1, y: -1)   // not an existing position
        }
        return CGPoint(x: min(max(0, origin.x), max(0, width - box.width)), y: min(max(0, origin.y), max(0, height - box.height)))
    }

    static func expectedAlignment(_ position: Position) -> NSTextAlignment {
        switch position {
        case .topLeft, .bottomLeft: .left
        case .top, .bottom: .center
        case .topRight, .bottomRight: .right
        default: .natural   // not an existing position
        }
    }

    @Test(arguments: existing)
    func isPlacedAsBefore(_ position: Position) {
        for (name, geometry) in Self.geometries {
            for size in Size.allCases {
                for look in [Look.plain, .frosted] {
                    let layout = Painter.layout(text: "Status Report", position: position, size: size, geometry: geometry, look: look)
                    let reference = Painter.layout(text: "Status Report", position: .bottomLeft, size: size, geometry: geometry, look: look)
                    let context = "\(position) \(name) \(size) \(look)"
                    #expect(layout.box.size == reference.box.size, "\(context): the box size depends only on text, size and look")
                    #expect(layout.box.origin == Self.expectedOrigin(position, box: layout.box.size, geometry: geometry), "\(context)")
                    #expect(layout.alignment == Self.expectedAlignment(position), "\(context)")
                    #expect(abs(layout.textRect.midX - layout.box.midX) < 0.001 && abs(layout.textRect.midY - layout.box.midY) < 0.001, "\(context)")
                    #expect(layout.font.pointSize == reference.font.pointSize, "\(context)")
                }
            }
        }
    }
}

/// Spec 016 FR-003, FR-004: the middle row sits halfway between the bottom and top rows, against the same sides.
@Suite struct MiddleRowTests {
    func layout(_ position: Position, _ geometry: DisplayGeometry, size: Size = .medium, look: Look = .plain) -> Painter.Layout {
        Painter.layout(text: "Status Report", position: position, size: size, geometry: geometry, look: look)
    }

    @Test(arguments: [Position.left, .center, .right])
    func isHalfwayBetweenTheBottomAndTopRows(_ position: Position) {
        for (name, geometry) in ExistingPositionsTests.geometries {
            for look in [Look.plain, .frosted] {
                let box = layout(position, geometry, look: look).box
                let bottom = layout(.bottomLeft, geometry, look: look).box, top = layout(.topLeft, geometry, look: look).box
                #expect(abs(box.midY - (bottom.midY + top.midY) / 2) < 0.001, "\(position) \(name) \(look)")
            }
        }
    }

    @Test func eachColumnLinesUpWithTheRowsAboveAndBelow() {
        for (name, geometry) in ExistingPositionsTests.geometries {
            #expect(layout(.left, geometry).box.minX == layout(.bottomLeft, geometry).box.minX, "\(name)")
            #expect(layout(.center, geometry).box.midX == layout(.bottom, geometry).box.midX, "\(name)")
            #expect(layout(.right, geometry).box.maxX == layout(.bottomRight, geometry).box.maxX, "\(name)")
        }
    }

    @Test func textAlignsToItsColumn() {
        let geometry = ExistingPositionsTests.geometries[0].geometry
        #expect(layout(.left, geometry).alignment == .left)
        #expect(layout(.center, geometry).alignment == .center)
        #expect(layout(.right, geometry).alignment == .right)
    }

    @Test func aBottomDockRaisesTheMiddleByHalfItsHeight() {
        let noDock = DisplayGeometry(pointWidth: 1440, pointHeight: 900, scale: 2, insetTop: 24)
        let dock = DisplayGeometry(pointWidth: 1440, pointHeight: 900, scale: 2, insetTop: 24, insetBottom: 70)
        #expect(abs(layout(.center, dock).box.midY - layout(.center, noDock).box.midY - 35) < 0.001)
    }
}
