import Foundation

/// Where an attachment's bytes live once the chat has been saved.
///
/// The thread itself goes through CloudKit, so the bytes are stripped out of it
/// - a term of screenshots would be megabytes of sync traffic for something the
/// model has already read. But "saved" should not mean the picture is gone: the
/// bytes are written beside the store, in the app group, where the app and the
/// share extension can both reach them and CloudKit never looks.
///
/// The consequence is deliberate and worth knowing: a chat opened on another
/// device shows the chip but cannot open the picture.
public enum AttachmentStore {

    private static var folder: URL? {
        let base = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: RungStore.appGroup)
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        guard let base else { return nil }
        let dir = base.appendingPathComponent("Attachments", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// - Returns: the file name to record, or nil if it could not be written.
    public static func save(_ attachment: AssistAttachment) -> String? {
        guard !attachment.data.isEmpty, let folder else { return attachment.fileName }
        let name = "\(attachment.id.uuidString).\(attachment.isPDF ? "pdf" : "img")"
        let url = folder.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: url.path) { return name }
        do {
            try attachment.data.write(to: url, options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    static func owns(_ name: String) -> Bool {
        let parts = name.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 2, parts[1] == "img" || parts[1] == "pdf",
              let value = UUID(uuidString: String(parts[0])) else { return false }
        return value.uuidString == parts[0].uppercased()
    }

    public static func load(_ name: String?) -> Data? {
        guard let name, owns(name), let folder else { return nil }
        return try? Data(contentsOf: folder.appendingPathComponent(name))
    }

    /// Bytes for a chip whether it is still live in this session or has been
    /// read back from a saved chat.
    public static func bytes(for attachment: AssistAttachment) -> Data? {
        if !attachment.data.isEmpty { return attachment.data }
        return load(attachment.fileName)
    }

    /// Drops files no surviving conversation refers to. Cheap, and it stops a
    /// term of screenshots quietly filling the phone.
    public static func prune(keeping names: Set<String>) {
        guard let folder else { return }
        let all = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        prune(in: folder, files: all, keeping: names)
    }

    static func prune(in folder: URL, files: [String], keeping names: Set<String>) {
        for file in files where owns(file) && !names.contains(file) {
            let url = folder.appendingPathComponent(file)
            guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]),
                  values.isRegularFile == true, values.isSymbolicLink == false else { continue }
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(file))
        }
    }
}
