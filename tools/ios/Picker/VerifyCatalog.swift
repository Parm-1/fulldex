import Foundation

@main
enum VerifyCatalog {
    static func main() throws {
        let prefix = "fulldex://play?id="
        let first = "0f0e0d0c0b0a0908"
        let second = "0102030405060708"
        func encode(_ value: String) -> String { Data(value.utf8).base64EncodedString() }
        let sample = ["HeartGold — A": encode(prefix + first), "HeartGold — B": encode(prefix + second)]
        let games = try Catalog.parse(JSONEncoder().encode(sample))
        precondition(games.map(\.id) == [first, second])
        let base = "livecontainer2://livecontainer-launch?bundle-name=FullDex.app&container-folder-name=Guest%20A&jit=false"
        let launch = try LaunchLink.make(base: base, game: games[1])
        let parts = URLComponents(string: launch)!
        let items = Dictionary(uniqueKeysWithValues: parts.queryItems!.map { ($0.name, $0.value!) })
        precondition(parts.scheme == "livecontainer2")
        precondition(items["bundle-name"] == "FullDex.app")
        precondition(items["container-folder-name"] == "Guest A")
        precondition(items["jit"] == "false")
        precondition(launch.hasPrefix(base + "&open-url="))
        precondition(items["open-url"] == sample["HeartGold — B"])
        let sameGameOldGuest = LaunchLink.selectionID(base: base, gameID: games[1].id)
        let sameGameNewGuest = LaunchLink.selectionID(base: base.replacingOccurrences(of: "Guest%20A", with: "Guest%20B"),
                                                     gameID: games[1].id)
        precondition(sameGameOldGuest != sameGameNewGuest)
        precondition(Data(base64Encoded: items["open-url"]!) == Data((prefix + second).utf8))

        for entry in ["not base64", encode("file:///Documents/game.nds"),
                      encode(prefix + "ABCD1234ABCD1234"), encode(prefix + first + "&a=1")] {
            let invalid = try JSONEncoder().encode(["Game": entry])
            precondition((try? Catalog.parse(invalid)) == nil)
        }
        let repeatedID = try JSONEncoder().encode(["A": sample["HeartGold — A"]!, "B": sample["HeartGold — A"]!])
        precondition((try? Catalog.parse(repeatedID)) == nil)
        for badURL in ["https://livecontainer-launch?bundle-name=example", base + "&open-url=abc",
                       base + "&bundle-name=Another.app", base + "&container-folder-name=Other",
                       base.replacingOccurrences(of: "Guest%20A", with: ""),
                       "livecontainer://livecontainer-launch?bundle-name=../Guest.app&container-folder-name=Guest"] {
            precondition((try? LaunchLink.validated(badURL)) == nil)
        }
        do {
            _ = try LaunchLink.validated("livecontainer://livecontainer-launch?bundle-name=FullDex.app")
            preconditionFailure("A copied URL without a pinned container must be rejected")
        } catch PickerError.missingContainer {
            // The setup UI can explain how to copy the URL with an explicit container.
        }
        let empty = try Catalog.parse(Data("{}".utf8))
        precondition(empty.isEmpty)
        if CommandLine.arguments.count > 1 {
            let url = URL(fileURLWithPath: CommandLine.arguments[1])
            let producedGames = try Catalog.parse(Data(contentsOf: url))
            precondition(producedGames.count == 3, "Expected three games from the guest exporter fixture")
            for game in producedGames {
                let forwarded = try LaunchLink.make(base: base, game: game)
                let encoded = URLComponents(string: forwarded)!.queryItems!.first { $0.name == "open-url" }!.value!
                precondition(Data(base64Encoded: encoded) == Data((prefix + game.id).utf8))
            }
            print("FullDex guest export decoded and forwarded three distinct games")
        }
        print("FullDex Picker catalog and LiveContainer URL fixture passed")
    }
}
