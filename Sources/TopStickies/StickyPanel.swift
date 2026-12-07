import AppKit

/// A non-activating floating panel that can join every Space, including other
/// apps' full-screen Spaces.
final class StickyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// Esc should not dismiss a note.
    override func cancelOperation(_ sender: Any?) {}
}
