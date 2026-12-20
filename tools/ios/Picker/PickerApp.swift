import SwiftUI
import UniformTypeIdentifiers

@main
struct FullDexPickerApp: App {
    var body: some Scene {
        WindowGroup { SetupView() }
    }
}

struct SetupView: View {
    @State private var settings = PickerSettings()
    @State private var draftURL = ""
    @State private var choosingFile = false
    @State private var busy = false
    @State private var notice = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Game Catalog") {
                    Button("Choose FullDex Shortcuts Folder…") { choosingFile = true }
                        .disabled(busy)
                    Button("Refresh Saved List") {
                        update { try await PickerStore.shared.refreshCatalog() }
                    }
                    .disabled(busy || settings.bookmark == nil)
                    if let catalogDate = settings.catalogReadAt, let games = settings.games {
                        Text("\(games.count) games · Saved \(catalogDate.formatted(date: .abbreviated, time: .shortened))")
                            .foregroundStyle(.secondary)
                        if settings.bookmark == nil {
                            Text("Choose the folder again to update this copy.")
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Text("Open FullDex in LiveContainer once, then choose its FullDex Shortcuts folder from Files.")
                            .foregroundStyle(.secondary)
                    }
                }
                Section("LiveContainer Launch URL") {
                    Text("Select a FullDex data container in LiveContainer before copying its launch URL.")
                        .foregroundStyle(.secondary)
                    TextField("Paste the copied launch URL", text: $draftURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .accessibilityLabel("LiveContainer launch URL")
                    Button("Save Launch URL") {
                        let input = draftURL
                        update { try await PickerStore.shared.setLaunchURL(input) }
                    }
                    .disabled(busy || draftURL.isEmpty || draftURL == settings.launchURL)
                    if !settings.launchURL.isEmpty && draftURL != settings.launchURL {
                        Text("After changing the launch target, choose the matching catalog and update your shortcut’s game selection.")
                            .foregroundStyle(.secondary)
                    }
                }
                Section("In Shortcuts") {
                    Text("Add Get FullDex Game Launch URL. Choose a game or use Ask Each Time. Pass its output to LiveContainer’s Launch App.")
                }
                if !notice.isEmpty {
                    Section { Text(notice) }
                }
            }
            .navigationTitle("FullDex Picker")
            .task {
                do {
                    settings = try await PickerStore.shared.load()
                    draftURL = settings.launchURL
                } catch {
                    notice = error.localizedDescription
                }
            }
            .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.folder]) { result in
                switch result {
                case let .success(url): update { try await PickerStore.shared.selectCatalogFolder(url) }
                case let .failure(error): notice = error.localizedDescription
                }
            }
        }
    }

    private func update(_ operation: @escaping () async throws -> PickerSettings) {
        busy = true
        notice = ""
        Task { @MainActor in
            defer { busy = false }
            do {
                let previousURL = settings.launchURL
                settings = try await operation()
                if settings.launchURL != previousURL { draftURL = settings.launchURL }
            } catch {
                notice = error.localizedDescription
            }
        }
    }
}
