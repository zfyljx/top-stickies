import AppKit

extension Notification.Name {
    static let topStickiesNotesDidChange = Notification.Name("TopStickiesNotesDidChange")
}


/// Owns all notes and their on-disk representation.
///
/// Notes live in `notes.json` inside the app support directory. Rich text is stored
/// inline as RTF (base64), so a note is a single self-contained record.
final class NoteStore {
    static let shared = NoteStore()

    struct Payload: Codable {
        var version: Int
        var notes: [Note]
        var closed: [Note]
    }

    private(set) var notes: [Note] = []
    private(set) var closedNotes: [Note] = []

    let directory: URL
    private let fileURL: URL
    private let backupURL: URL
    private var pendingSave: DispatchWorkItem?
    private var didBackupThisSession = false

    /// Called after any mutation. Used by the menu bar to refresh.
    var onChange: (() -> Void)?

    static var defaultDirectory: URL {
        if let custom = ProcessInfo.processInfo.environment["TOPSTICKIES_DATA_DIR"], !custom.isEmpty {
            return URL(fileURLWithPath: custom, isDirectory: true)
        }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("TopStickies", isDirectory: true)
    }

    init(directory: URL = NoteStore.defaultDirectory) {
        self.directory = directory
        self.fileURL = directory.appendingPathComponent("notes.json")
        self.backupURL = directory.appendingPathComponent("notes.backup.json")

        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            NSLog("TopStickies: cannot create data directory: \(error)")
        }
        load()
    }

    // MARK: - Loading

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }

        if let payload = decode(fileURL) {
            notes = payload.notes
            closedNotes = payload.closed
            return
        }

        // Primary file is unreadable. Preserve it for debugging and try the backup.
        NSLog("TopStickies: notes.json could not be decoded, trying backup")
        let stamp = Int(Date().timeIntervalSince1970)
        let corruptURL = directory.appendingPathComponent("notes.corrupt-\(stamp).json")
        try? FileManager.default.copyItem(at: fileURL, to: corruptURL)

        if let payload = decode(backupURL) {
            notes = payload.notes
            closedNotes = payload.closed
            NSLog("TopStickies: restored from backup")
            saveNow()
        }
    }

    private func decode(_ url: URL) -> Payload? {
        guard let data = try? Data(contentsOf: url), !data.isEmpty else { return nil }
        do {
            return try JSONDecoder().decode(Payload.self, from: data)
        } catch {
            NSLog("TopStickies: failed to decode \(url.lastPathComponent): \(error)")
            return nil
        }
    }

    // MARK: - Mutations

    @discardableResult
    func add(_ note: Note) -> Note {
        notes.append(note)
        didChange()
        return note
    }

    func update(_ note: Note) {
        guard let index = notes.firstIndex(where: { $0.id == note.id }) else { return }
        notes[index] = note
        didChange()
    }

    func note(withID id: UUID) -> Note? {
        notes.first(where: { $0.id == id })
    }

    func close(_ id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        var note = notes.remove(at: index)
        note.closedAt = Date()
        closedNotes.insert(note, at: 0)
        if closedNotes.count > 25 {
            closedNotes.removeLast(closedNotes.count - 25)
        }
        didChange()
    }

    @discardableResult
    func reopen(_ id: UUID) -> Note? {
        guard let index = closedNotes.firstIndex(where: { $0.id == id }) else { return nil }
        var note = closedNotes.remove(at: index)
        note.closedAt = nil
        notes.append(note)
        didChange()
        return note
    }

    func delete(_ id: UUID) {
        notes.removeAll(where: { $0.id == id })
        didChange()
    }

    func deleteClosed(_ id: UUID) {
        closedNotes.removeAll(where: { $0.id == id })
        didChange()
    }

    func clearClosedHistory() {
        closedNotes.removeAll()
        didChange()
    }

    // MARK: - Saving

    private func didChange() {
        scheduleSave()
        onChange?()
        NotificationCenter.default.post(name: .topStickiesNotesDidChange, object: self)
    }

    private func scheduleSave() {
        pendingSave?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.saveNow()
        }
        pendingSave = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: item)
    }

    func saveNow() {
        pendingSave?.cancel()
        pendingSave = nil

        let payload = Payload(version: 1, notes: notes, closed: closedNotes)
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            let data = try encoder.encode(payload)

            if !didBackupThisSession, FileManager.default.fileExists(atPath: fileURL.path) {
                try? FileManager.default.removeItem(at: backupURL)
                try? FileManager.default.copyItem(at: fileURL, to: backupURL)
                didBackupThisSession = true
            }

            try data.write(to: fileURL, options: .atomic)
        } catch {
            NSLog("TopStickies: failed to save notes: \(error)")
        }
    }
}
