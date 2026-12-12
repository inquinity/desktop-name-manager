import Foundation

public struct SetLabelResult: Equatable, Sendable {
    public var label: Label
    public var displayName: String
    /// True when the Desktop already had a label that this one replaced.
    public var replaced: Bool
}

extension SetLabelResult {
    /// The line `dnm set` prints, for example: Labeled "Email" on Built-in Display (halo, light text, bottom-left, large).
    public var confirmation: String {
        "Labeled \"\(label.text.value)\" on \(displayName) (\(label.look.rawValue), \(label.textColor) text, \(label.position.rawValue), \(label.size.rawValue))."
    }
}

extension DesktopLabeler {
    /// Puts a label on the current Desktop of `display` (FR-001 to FR-009).
    ///
    /// Order matters for crash safety: the stamp file is written, then the manifest saved, then the
    /// wallpaper set. A failure at the last step is rolled back, so nothing half-applied is left behind.
    /// `options` are what was given: a `nil` option is left out and chosen by `resolve`.
    @discardableResult
    public func setLabel(_ text: LabelText, options: LabelOptions = LabelOptions(), on display: Display) throws -> SetLabelResult {
        try setLabel(text, request: OptionRequest(given: options), on: display)
    }

    /// Puts a label on the current Desktop of `display`, choosing every option left out in `request` (spec 017).
    @discardableResult
    public func setLabel(_ text: LabelText, request: OptionRequest, on display: Display) throws -> SetLabelResult {
        // One run at a time: read, decide, write and set the wallpaper without another run interleaving.
        try store.exclusive { try performSetLabel(text, request: request, on: display) }
    }

    /// The options a label is made with (spec 017, data-model.md Resolution), option by option: the one given; else,
    /// on a relabel, the replaced label's own (an automatic style or color stays automatic); else the stored default;
    /// else the built-in default, which is `nil` here (automatic, `Position.default`, `Size.default`).
    public static func resolve(_ request: OptionRequest, keeping old: Label?, defaults: LabelDefaults?) -> LabelOptions {
        let kept = old.map { label in
            OptionRequest(style: Choice(label.automatic.contains(.look) ? nil : label.look),
                          textColor: Choice(label.automatic.contains(.textColor) ? nil : label.textColor),
                          position: label.automatic.contains(.position) ? nil : label.position,
                          size: label.automatic.contains(.size) ? nil : label.size)
        }
        // On a relabel, an option the old label took as built in stays built in, rather than taking a default.
        let stored = old == nil ? defaults : nil
        let style = request.style ?? kept?.style ?? stored?.style
        let textColor = request.textColor ?? kept?.textColor ?? stored?.textColor
        return LabelOptions(look: style?.value, textColor: textColor?.value,
                            position: request.position ?? kept?.position ?? stored?.position,
                            size: request.size ?? kept?.size ?? stored?.size)
    }

    private func performSetLabel(_ text: LabelText, request: OptionRequest, on display: Display) throws -> SetLabelResult {
        try housekeeping()
        let current = try system.currentWallpaper(on: display)
        let manifest = try store.readManifest()

        let (original, replacing) = try labelingSource(current, in: manifest)
        // The relabel rule (step 2) is spec 017's user story 3; until then a relabel resolves like a new label.
        let options = Self.resolve(request, keeping: nil, defaults: manifest.defaults)

        // Render from the recorded original, never from a previous stamp, so labels do not stack.
        let baseURL = try Self.resolve(original)
        let now = time.now
        let shown = try shownFileNames()

        // The same request as an existing label (a Desktop deleted and made again, a label removed and set again):
        // use its image instead of rendering another (spec 009).
        let key = ReuseKey.make(original: original, originalURL: baseURL, text: text, options: options, display: display)
        if let reused = manifest.stamps.first(where: { $0.reuseKey == key && store.stampFileExists(named: $0.fileName) }) {
            return try reuse(reused, replacing: replacing, original: original, on: display, now: now, shown: shown)
        }

        let base = try Backdrop.loadImage(at: baseURL)
        let backdrop = try Backdrop.compose(base: base, placement: Backdrop.Placement(Self.placement(of: original)), geometry: display.geometry)
        let rendered = try LabelRenderer.render(backdrop: backdrop, text: text, options: options, geometry: display.geometry)
        let data = try ImageWriter.encode(rendered.image)

        let id = UUID()
        let fileName = "\(id.uuidString).dnm.\(ImageWriter.fileExtension)"
        let stampURL = store.fileURL(named: fileName)
        try store.writeStampFile(data, named: fileName)

        let snapshot: Manifest
        do {
            snapshot = try store.transaction { manifest in
                let before = manifest
                Self.markSeen(shown, at: now, in: &manifest)
                // Bookkeeping only (for undo and cleanup): other Desktops may still show the old image, which
                // stays untouched on disk.
                if let replacing, let index = manifest.stamps.firstIndex(where: { $0.id == replacing.id }) {
                    if manifest.stamps[index].isActive { manifest.stamps[index].state = .retired(at: now, reason: .replaced) }
                    manifest.stamps[index].supersededBy = id
                }
                manifest.stamps.append(Stamp(id: id, fileName: fileName, label: rendered.label, original: original,
                                             displayUUID: display.uuid, displayName: display.name,
                                             pixelWidth: rendered.image.width,
                                             pixelHeight: rendered.image.height, createdAt: now, reuseKey: key, lastSeen: now))
                manifest.changes.removeAll { $0.displayUUID == display.uuid }
                manifest.changes.append(ChangeRecord(displayUUID: display.uuid, kind: replacing == nil ? .set : .replace, at: now,
                                                     produced: .stamp(id: id),
                                                     before: replacing.map { .stamp(id: $0.id) } ?? .original(original)))
                return before
            }
        } catch {
            store.removeFile(named: fileName)
            throw error
        }

        do {
            try apply(stampURL, placement: Self.stampPlacement(fill: original.fillColor), on: display)
        } catch {
            // Undo the bookkeeping so a failed set leaves nothing behind.
            try? store.transaction { $0 = snapshot }
            store.removeFile(named: fileName)
            throw error
        }
        return SetLabelResult(label: rendered.label, displayName: display.name, replaced: replacing != nil)
    }

    /// Where the unlabeled picture comes from: our own stamp's recorded original, or the wallpaper itself, and the
    /// stamp a new label would replace. Throws for a wallpaper that cannot be labeled. `setLabel` and the app's
    /// preview both use this, so the preview is of the image `setLabel` would stamp.
    func labelingSource(_ current: CurrentWallpaper, in manifest: Manifest) throws -> (original: Original, replacing: Stamp?) {
        if let ours = stamp(for: current.url, in: manifest) {
            // Any of our labels showing here counts, whatever its record says: macOS gives new Desktops a
            // copy of the first Desktop's image, so one labeled image can be on several Desktops.
            return (ours.original, ours)
        }
        // A file named like ours that this store does not know (another store, a lost manifest) must not
        // become an "original": it would stack labels and be deleted by that store's cleanup.
        if let url = current.url, Housekeeping.isOurFileName(url.lastPathComponent) {
            throw DnmError.failure("The wallpaper \(url.lastPathComponent) was made by this tool but is not in this store (another build or a lost manifest). Choose a wallpaper in System Settings > Wallpaper, then run again. Nothing was changed.")
        }
        switch try WallpaperKind.classify(current) {
        case .unsupported(let reason): throw DnmError.unsupportedWallpaper(reason)
        case .noFile: throw DnmError.noWallpaperFile
        case .unreadable(let name): throw DnmError.unreadableWallpaper(name)
        case .supported(let url): return (Self.original(from: current, url: url), nil)
        }
    }

    /// Puts an existing label's image on the Desktop instead of making a new one: the label of a deleted Desktop (still
    /// active), or one removed earlier (retired, now revived).
    private func reuse(_ stamp: Stamp, replacing: Stamp?, original: Original, on display: Display,
                       now: Date, shown: Set<String>) throws -> SetLabelResult {
        let stampURL = store.fileURL(named: stamp.fileName)
        let snapshot = try store.transaction { manifest -> Manifest in
            let before = manifest
            Self.markSeen(shown, at: now, in: &manifest)
            guard let index = manifest.stamps.firstIndex(where: { $0.id == stamp.id }) else { return before }
            manifest.stamps[index].lastSeen = now
            let reusedFrom = manifest.stamps[index].state
            // The same label asked for again on the Desktop that shows it: it is active again (another Desktop may
            // have retired it), and the undo record stays.
            if replacing?.id == stamp.id {
                manifest.stamps[index].state = .active
                manifest.stamps[index].supersededBy = nil
                return before
            }
            if let replacing, let old = manifest.stamps.firstIndex(where: { $0.id == replacing.id }) {
                if manifest.stamps[old].isActive { manifest.stamps[old].state = .retired(at: now, reason: .replaced) }
                manifest.stamps[old].supersededBy = stamp.id
            }
            manifest.stamps[index].state = .active
            manifest.stamps[index].supersededBy = nil
            manifest.changes.removeAll { $0.displayUUID == display.uuid }
            manifest.changes.append(ChangeRecord(displayUUID: display.uuid, kind: replacing == nil ? .set : .replace, at: now,
                                                 produced: .stamp(id: stamp.id),
                                                 before: replacing.map { .stamp(id: $0.id) } ?? .original(original),
                                                 reusedFrom: reusedFrom))
            return before
        }
        do {
            try apply(stampURL, placement: Self.stampPlacement(fill: stamp.original.fillColor), on: display)
        } catch {
            try? store.transaction { $0 = snapshot }
            throw error
        }
        return SetLabelResult(label: stamp.label, displayName: display.name, replaced: replacing != nil)
    }
}
