import AppKit

// MARK: - Dates

enum AppDate {
    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "HH:mm"
        return f
    }()

    private static let monthDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日"
        return f
    }()

    private static let yearFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月d日"
        return f
    }()

    static func noteTimestamp(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "今天 \(timeFormatter.string(from: date))"
        }
        if calendar.isDateInYesterday(date) {
            return "昨天 \(timeFormatter.string(from: date))"
        }
        if calendar.component(.year, from: date) == calendar.component(.year, from: Date()) {
            return "\(monthDayFormatter.string(from: date)) \(timeFormatter.string(from: date))"
        }
        return yearFormatter.string(from: date)
    }

    static func menuTimestamp(_ date: Date) -> String {
        noteTimestamp(date)
    }
}

// MARK: - Window geometry

enum WindowGeometry {
    static func screenForMouse() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main ?? NSScreen.screens.first
    }

    /// Makes sure a saved note frame is still reachable on the current screen setup.
    static func clamped(_ frame: CGRect, minWidth: CGFloat = NoteLayout.minWidth) -> CGRect {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return frame }

        var f = frame
        f.size.width = max(minWidth, f.width)
        f.size.height = max(NoteLayout.minHeight, f.height)

        let headerRegion = CGRect(
            x: f.minX,
            y: f.maxY - NoteLayout.headerHeight,
            width: min(f.width, 140),
            height: NoteLayout.headerHeight
        )
        if screens.contains(where: { $0.visibleFrame.intersects(headerRegion) }) {
            return f
        }

        let visible = (NSScreen.main ?? screens[0]).visibleFrame
        f.size.width = min(f.width, max(minWidth, visible.width - 40))
        f.size.height = min(f.height, max(NoteLayout.minHeight, visible.height - 40))
        f.origin.x = visible.midX - f.width / 2
        f.origin.y = visible.midY - f.height / 2
        return f
    }

    static func collapsedFrame(from expanded: CGRect) -> CGRect {
        CGRect(
            x: expanded.minX,
            y: expanded.maxY - NoteLayout.collapsedHeight,
            width: expanded.width,
            height: NoteLayout.collapsedHeight
        )
    }

    static func newNoteFrame(existingCount: Int) -> CGRect {
        let screen = screenForMouse()
        let visible = screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1280, height: 800)
        let size = CGSize(
            width: min(NoteLayout.defaultSize.width, visible.width - 40),
            height: min(NoteLayout.defaultSize.height, visible.height - 40)
        )
        let step: CGFloat = 26
        let offset = CGFloat(existingCount % 6) * step
        var origin = CGPoint(
            x: visible.maxX - size.width - 28 - offset,
            y: visible.maxY - size.height - 28 - offset
        )
        origin.x = max(visible.minX + 20, origin.x)
        origin.y = max(visible.minY + 20, origin.y)
        return CGRect(origin: origin, size: size)
    }
}

// MARK: - Small drawing helpers

enum AppImages {
    static func colorDot(_ color: NSColor, diameter: CGFloat = 10) -> NSImage {
        let size = NSSize(width: diameter + 4, height: diameter + 4)
        let image = NSImage(size: size, flipped: false) { rect in
            let circle = NSBezierPath(ovalIn: rect.insetBy(dx: 2, dy: 2))
            color.setFill()
            circle.fill()
            NSColor.black.withAlphaComponent(0.14).setStroke()
            circle.lineWidth = 1
            circle.stroke()
            return true
        }
        image.isTemplate = false
        return image
    }

    static func swatch(
        _ color: NSColor,
        diameter: CGFloat = 14,
        selected: Bool = false,
        ringColor: NSColor = .black,
        withWhiteRing: Bool = false
    ) -> NSImage {
        let padding: CGFloat = 4
        let size = NSSize(width: diameter + padding * 2, height: diameter + padding * 2)
        let image = NSImage(size: size, flipped: false) { rect in
            let circleRect = rect.insetBy(dx: padding, dy: padding)
            let circle = NSBezierPath(ovalIn: circleRect)
            color.setFill()
            circle.fill()

            if withWhiteRing {
                NSColor.white.withAlphaComponent(0.92).setStroke()
                circle.lineWidth = 2
                circle.stroke()
                NSColor.black.withAlphaComponent(0.22).setStroke()
                circle.lineWidth = 0.75
                circle.stroke()
            } else if selected {
                ringColor.withAlphaComponent(0.85).setStroke()
                circle.lineWidth = 2.5
                circle.stroke()
            } else {
                NSColor.black.withAlphaComponent(0.16).setStroke()
                circle.lineWidth = 1
                circle.stroke()
            }
            return true
        }
        image.isTemplate = false
        return image
    }
}

// MARK: - Text helpers

extension String {
    /// Trimmed single-line preview used for menu items.
    var singleLinePreview: String {
        let flattened = replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if flattened.count > 80 {
            return String(flattened.prefix(80)) + "…"
        }
        return flattened
    }
}
