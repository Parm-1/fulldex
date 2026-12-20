import AppIntents
import Foundation

struct FullDexGame: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "FullDex Game"
    static let defaultQuery = FullDexGameQuery()

    let id: String
    let title: String

    init(_ game: CatalogGame, base: String) {
        id = LaunchLink.selectionID(base: base, gameID: game.id)
        title = game.title
    }

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(title)") }
}

struct FullDexGameQuery: EntityStringQuery {
    func suggestedEntities() async throws -> [FullDexGame] {
        let settings = try await PickerStore.shared.settingsForShortcuts()
        guard !settings.launchURL.isEmpty else { return [] }
        return (settings.games ?? []).map { FullDexGame($0, base: settings.launchURL) }
    }

    func entities(matching string: String) async throws -> [FullDexGame] {
        let games = try await suggestedEntities()
        return string.isEmpty ? games : games.filter { $0.title.localizedStandardContains(string) }
    }

    func entities(for identifiers: [String]) async throws -> [FullDexGame] {
        let games = try await suggestedEntities()
        let byID = Dictionary(uniqueKeysWithValues: games.map { ($0.id, $0) })
        return identifiers.compactMap { byID[$0] }
    }
}

struct FullDexGameURLIntent: AppIntent {
    static let title: LocalizedStringResource = "Get FullDex Game Launch URL"
    static let description = IntentDescription("Choose a FullDex game and pass the URL to LiveContainer’s Launch App action.")
    static let openAppWhenRun = false

    @Parameter(title: "Game")
    var game: FullDexGame

    static var parameterSummary: some ParameterSummary {
        Summary("Get launch URL for \(\.$game)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let settings = try await PickerStore.shared.settingsForShortcuts(forceRefresh: true)
        guard let games = settings.games else { throw PickerError.noCatalog }
        guard !settings.launchURL.isEmpty else { throw PickerError.noLaunchURL }
        guard let selected = games.first(where: {
            LaunchLink.selectionID(base: settings.launchURL, gameID: $0.id) == game.id
        }) else { throw PickerError.missingGame }
        return .result(value: try LaunchLink.make(base: settings.launchURL, game: selected))
    }
}
