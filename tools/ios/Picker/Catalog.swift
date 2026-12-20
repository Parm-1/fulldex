import Foundation

struct CatalogGame: Codable, Sendable, Equatable {
    let id: String
    let title: String
    let encodedLink: String
}

enum PickerError: LocalizedError {
    case invalidCatalog, invalidLaunchURL, missingContainer, noCatalog, noLaunchURL, missingGame, inaccessibleFile

    var errorDescription: String? {
        switch self {
        case .invalidCatalog: "Choose a valid FullDex-Games.json exported by FullDex."
        case .invalidLaunchURL: "Paste the FullDex launch URL copied from LiveContainer."
        case .missingContainer: "Select a data container in LiveContainer, then copy its FullDex launch URL again."
        case .noCatalog: "Open FullDex Picker and choose the FullDex Shortcuts folder first."
        case .noLaunchURL: "Open FullDex Picker and save the LiveContainer launch URL first."
        case .missingGame: "This game is no longer in the catalog. Choose it again in Shortcuts."
        case .inaccessibleFile: "Choose the FullDex catalog again in Files to refresh the saved list."
        }
    }
}

enum Catalog {
    static let folderName = "FullDex Shortcuts"
    static let fileName = "FullDex-Games.json"
    static let byteLimit = 2 * 1024 * 1024
    private static let linkPrefix = "fulldex://play?id="

    static func parse(_ data: Data) throws -> [CatalogGame] {
        guard data.count <= byteLimit,
              let entries = try? JSONDecoder().decode([String: String].self, from: data)
        else { throw PickerError.invalidCatalog }
        var ids = Set<String>()
        return try entries.map { key, encoded in
            guard !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  encoded.utf8.count == ((linkPrefix.utf8.count + 16 + 2) / 3) * 4,
                  let bytes = Data(base64Encoded: encoded),
                  bytes.base64EncodedString() == encoded,
                  let link = String(data: bytes, encoding: .utf8),
                  link.hasPrefix(linkPrefix)
            else { throw PickerError.invalidCatalog }
            let id = String(link.dropFirst(linkPrefix.count))
            guard id.utf8.count == 16, id.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }),
                  ids.insert(id).inserted
            else { throw PickerError.invalidCatalog }
            return CatalogGame(id: id, title: key, encodedLink: encoded)
        }.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }
}

enum LaunchLink {
    static func validated(_ input: String) throws -> URLComponents {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parts = URLComponents(string: text),
              let scheme = parts.scheme?.lowercased(),
              ["livecontainer", "livecontainer1", "livecontainer2", "livecontainer3"].contains(scheme),
              parts.host == "livecontainer-launch", parts.path.isEmpty, parts.user == nil,
              parts.password == nil, parts.port == nil, parts.fragment == nil,
              let items = parts.queryItems,
              !items.contains(where: { $0.name == "open-url" }),
              hasUniqueValue("bundle-name", in: items)
        else { throw PickerError.invalidLaunchURL }
        guard items.contains(where: { $0.name == "container-folder-name" }) else { throw PickerError.missingContainer }
        guard hasUniqueValue("container-folder-name", in: items) else { throw PickerError.invalidLaunchURL }
        return parts
    }

    // Saved Shortcuts choices belong to a particular guest launch target.
    static func selectionID(base: String, gameID: String) -> String {
        Data(base.utf8).base64EncodedString() + ":" + gameID
    }

    static func make(base: String, game: CatalogGame) throws -> String {
        var parts = try validated(base)
        let encoded = game.encodedLink.addingPercentEncoding(withAllowedCharacters: .alphanumerics)!
        parts.percentEncodedQuery = (parts.percentEncodedQuery ?? "") + "&open-url=" + encoded
        return parts.string!
    }

    private static func hasUniqueValue(_ name: String, in items: [URLQueryItem]) -> Bool {
        let matching = items.filter { $0.name == name }
        guard matching.count == 1, let value = matching[0].value else { return false }
        return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && value != "." && value != ".."
            && !value.contains("/") && !value.contains("\\")
            && value.rangeOfCharacter(from: .controlCharacters) == nil
    }
}
