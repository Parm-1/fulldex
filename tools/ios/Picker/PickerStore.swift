import Foundation

struct PickerSettings: Codable, Sendable {
    var games: [CatalogGame]?
    var catalogReadAt: Date?
    var bookmark: Data?
    var launchURL = ""
}

// Shortcuts can query the installed app in the background. Use one saved
// snapshot, independent of the lifetime of the setup view or external access.
actor PickerStore {
    static let shared = PickerStore()

    private var settingsURL: URL {
        get throws {
            try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                        appropriateFor: nil, create: true)
                .appendingPathComponent("picker.json")
        }
    }

    func load() throws -> PickerSettings {
        do {
            return try JSONDecoder().decode(PickerSettings.self, from: Data(contentsOf: settingsURL))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return PickerSettings()
        }
    }

    func setLaunchURL(_ value: String) throws -> PickerSettings {
        let url = try LaunchLink.validated(value)
        var settings = try load()
        if !settings.launchURL.isEmpty, settings.launchURL != url.string {
            settings = PickerSettings()
        }
        settings.launchURL = url.string!
        try save(settings)
        return settings
    }

    // A catalog read runs serially with setup changes and writes. Shortcuts may
    // ask for suggestions, search, and resolve identifiers in quick succession.
    private var lastRefreshAttempt: Date?

    func settingsForShortcuts(forceRefresh: Bool = false) throws -> PickerSettings {
        let saved = try load()
        guard saved.bookmark != nil else { return saved }
        if !forceRefresh, let lastRefreshAttempt, Date().timeIntervalSince(lastRefreshAttempt) < 2 {
            return saved
        }
        lastRefreshAttempt = Date()
        return (try? refreshCatalog()) ?? saved
    }

    func selectCatalogFolder(_ url: URL) throws -> PickerSettings {
        guard url.lastPathComponent == Catalog.folderName else { throw PickerError.inaccessibleFile }
        return try readCatalog(in: url, selecting: true)
    }

    func refreshCatalog() throws -> PickerSettings {
        guard let bookmark = try load().bookmark else { throw PickerError.inaccessibleFile }
        var stale = false
        let url: URL
        do {
            url = try URL(resolvingBookmarkData: bookmark, options: .withoutUI, relativeTo: nil,
                          bookmarkDataIsStale: &stale)
        } catch {
            throw PickerError.inaccessibleFile
        }
        guard !stale, url.lastPathComponent == Catalog.folderName else { throw PickerError.inaccessibleFile }
        return try readCatalog(in: url, selecting: false)
    }

    private func readCatalog(in folder: URL, selecting: Bool) throws -> PickerSettings {
        let hasScope = folder.startAccessingSecurityScopedResource()
        defer { if hasScope { folder.stopAccessingSecurityScopedResource() } }
        // The guest atomically replaces this file as its library changes. The
        // bookmark points at the containing folder, whose identity stays stable.
        let url = folder.appendingPathComponent(Catalog.fileName, isDirectory: false)
        let coordinator = NSFileCoordinator(filePresenter: nil)
        var coordinationError: NSError?
        var read: Result<Data, Error> = .failure(PickerError.inaccessibleFile)
        coordinator.coordinate(readingItemAt: url, options: .withoutChanges, error: &coordinationError) { file in
            read = Result {
                let handle = try FileHandle(forReadingFrom: file)
                defer { try? handle.close() }
                return try handle.read(upToCount: Catalog.byteLimit + 1) ?? Data()
            }
        }
        if coordinationError != nil { throw PickerError.inaccessibleFile }
        guard case let .success(data) = read else { throw PickerError.inaccessibleFile }

        var settings = try load()
        let games = try Catalog.parse(data)
        if selecting {
            settings.bookmark = try? folder.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil,
                                                         relativeTo: nil)
        }
        settings.games = games
        settings.catalogReadAt = Date()
        try save(settings)
        return settings
    }

    private func save(_ settings: PickerSettings) throws {
        try JSONEncoder().encode(settings).write(to: settingsURL, options: .atomic)
    }
}
