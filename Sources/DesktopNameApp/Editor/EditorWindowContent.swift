import SwiftUI

/// What the Style and Preview window shows (spec 018): the editor for the session's draft, with the display menu and
/// "Use as Defaults". `onClose` runs when Apply, Remove Label, Cancel or Escape closed the draft.
public struct EditorWindowContent: View {
    let session: EditorSession
    let onClose: () -> Void

    public init(session: EditorSession, onClose: @escaping () -> Void) {
        self.session = session
        self.onClose = onClose
    }

    public var body: some View {
        if let draft = session.draft {
            EditorView(draft: draft, session: session, onClose: onClose).id(ObjectIdentifier(draft))
        }
    }
}
