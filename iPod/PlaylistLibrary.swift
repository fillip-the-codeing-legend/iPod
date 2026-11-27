import Combine
import Foundation

struct MusicPlaylist: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var trackIDs: [UUID]
    let createdAt: Date

    init(id: UUID = UUID(), name: String, trackIDs: [UUID] = [], createdAt: Date = .now) {
        self.id = id
        self.name = name
        self.trackIDs = trackIDs
        self.createdAt = createdAt
    }
}

@MainActor
final class PlaylistLibrary: ObservableObject {
    enum PlaylistError: LocalizedError {
        case emptyName
        case duplicateName
        case missingPlaylist

        var errorDescription: String? {
            switch self {
            case .emptyName: "Skriv inn et navn på spillelisten."
            case .duplicateName: "En spilleliste med dette navnet finnes allerede."
            case .missingPlaylist: "Spillelisten finnes ikke lenger."
            }
        }
    }

    @Published private(set) var playlists: [MusicPlaylist] = []

    private let defaultsKey = "library.playlists.v1"

    init() {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let saved = try? JSONDecoder().decode([MusicPlaylist].self, from: data) else { return }
        playlists = saved.sorted { $0.createdAt < $1.createdAt }
    }

    @discardableResult
    func createPlaylist(named rawName: String) throws -> MusicPlaylist {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw PlaylistError.emptyName }
        guard !playlists.contains(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) else {
            throw PlaylistError.duplicateName
        }

        let playlist = MusicPlaylist(name: name)
        playlists.append(playlist)
        try persist()
        return playlist
    }

    func add(_ track: MusicTrack, to playlistID: UUID) throws {
        guard let index = playlists.firstIndex(where: { $0.id == playlistID }) else {
            throw PlaylistError.missingPlaylist
        }
        guard !playlists[index].trackIDs.contains(track.id) else { return }
        playlists[index].trackIDs.append(track.id)
        try persist()
    }

    func removeTrack(id trackID: UUID, from playlistID: UUID) throws {
        guard let index = playlists.firstIndex(where: { $0.id == playlistID }) else {
            throw PlaylistError.missingPlaylist
        }
        playlists[index].trackIDs.removeAll { $0 == trackID }
        try persist()
    }

    func deletePlaylist(id: UUID) throws {
        playlists.removeAll { $0.id == id }
        try persist()
    }

    private func persist() throws {
        let data = try JSONEncoder().encode(playlists)
        UserDefaults.standard.set(data, forKey: defaultsKey)
    }
}
