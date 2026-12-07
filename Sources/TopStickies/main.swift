import AppKit

let arguments = CommandLine.arguments
if let index = arguments.firstIndex(of: "--snapshot"), index + 1 < arguments.count {
    SnapshotTool.run(path: arguments[index + 1])
    exit(0)
}
if let index = arguments.firstIndex(of: "--snapshot-popover"), index + 2 < arguments.count {
    SnapshotTool.runPopover(path: arguments[index + 1], kind: arguments[index + 2])
    exit(0)
}
if let index = arguments.firstIndex(of: "--snapshot-sample"), index + 2 < arguments.count {
    SnapshotTool.runSample(path: arguments[index + 1], colorRaw: arguments[index + 2])
    exit(0)
}
if let index = arguments.firstIndex(of: "--snapshot-settings"), index + 1 < arguments.count {
    SnapshotTool.runSettings(path: arguments[index + 1])
    exit(0)
}
if let index = arguments.firstIndex(of: "--snapshot-settings-switch"), index + 1 < arguments.count {
    SnapshotTool.runSettingsSwitch(path: arguments[index + 1])
    exit(0)
}
if let index = arguments.firstIndex(of: "--snapshot-note-switch"), index + 1 < arguments.count {
    SnapshotTool.runNoteSwitch(path: arguments[index + 1])
    exit(0)
}
if let index = arguments.firstIndex(of: "--snapshot-manager"), index + 1 < arguments.count {
    SnapshotTool.runManager(path: arguments[index + 1])
    exit(0)
}
if let index = arguments.firstIndex(of: "--snapshot-locked"), index + 1 < arguments.count {
    SnapshotTool.runLocked(path: arguments[index + 1])
    exit(0)
}
if let index = arguments.firstIndex(of: "--snapshot-tooltip"), index + 1 < arguments.count {
    SnapshotTool.runTooltip(path: arguments[index + 1])
    exit(0)
}
if let index = arguments.firstIndex(of: "--snapshot-todo"), index + 1 < arguments.count {
    SnapshotTool.runTodo(path: arguments[index + 1])
    exit(0)
}
if let index = arguments.firstIndex(of: "--snapshot-drawing"), index + 1 < arguments.count {
    SnapshotTool.runDrawing(path: arguments[index + 1])
    exit(0)
}
if let index = arguments.firstIndex(of: "--snapshot-mode-tooltip"), index + 1 < arguments.count {
    SnapshotTool.runModeTooltip(path: arguments[index + 1])
    exit(0)
}

#if DEBUG
if arguments.contains("--self-test") {
    exit(SelfTest.run())
}
#endif

let application = NSApplication.shared
let appDelegate = AppDelegate()
application.delegate = appDelegate
application.setActivationPolicy(.accessory)
application.run()
