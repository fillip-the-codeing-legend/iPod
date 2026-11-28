import Combine
import Foundation

struct SpotifyLink: Identifiable, Codable, Equatable {
    enum Kind: String, Codable {
        case track
        case playlist

        var defaultTitle: String {
            switch self {
            case .track: "Spotify-sang"
            case .playlist: "Spotify-spilleliste"
            }
        }
    }

    let id: UUID
    var uri: String
    var title: String
    var kind: Kind

    init(id: UUID = UUID(), uri: String, title: String, kind: Kind) {
        self.id = id
        self.uri = uri
        self.title = title
        self.kind = kind
    }
}

@MainActor
final class SpotifyLinkLibrary: ObservableObject {
    enum LinkError: LocalizedError {
        case invalidLink
        case duplicateLink

        var errorDescription: String? {
            switch self {
            case .invalidLink:
                "Lim inn en Spotify-lenke til en sang eller spilleliste."
            case .duplicateLink:
                "Denne Spotify-lenken er allerede lagret."
            }
        }
    }

    @Published private(set) var links: [SpotifyLink] = []

    private let defaultsKey = "library.spotifyLinks.v1"

    init() {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let saved = try? JSONDecoder().decode([SpotifyLink].self, from: data) else { return }
        links = saved
    }

    func add(_ rawValue: String) throws {
        guard let parsed = Self.parse(rawValue) else { throw LinkError.invalidLink }
        guard !links.contains(where: { $0.uri == parsed.uri }) else { throw LinkError.duplicateLink }
        links.append(SpotifyLink(uri: parsed.uri, title: parsed.kind.defaultTitle, kind: parsed.kind))
        try persist()
    }

    func remove(_ link: SpotifyLink) throws {
        links.removeAll { $0.id == link.id }
        try persist()
    }

    func removeAll() {
        links = []
        try? persist()
    }

    func updateTitle(for uri: String, title: String) {
        guard let index = links.firstIndex(where: { $0.uri == uri }),
              !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              links[index].title != title else { return }
        links[index].title = title
        try? persist()
    }

    private static func parse(_ value: String) -> (uri: String, kind: SpotifyLink.Kind)? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let components = trimmed.split(separator: ":")
        if components.count == 3, components[0] == "spotify" {
            guard let kind = kind(for: String(components[1])) else { return nil }
            let id = String(components[2])
            guard !id.isEmpty else { return nil }
            return ("spotify:\(kind.rawValue):\(id)", kind)
        }

        guard let url = URL(string: trimmed),
              url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              host == "open.spotify.com" || host == "www.open.spotify.com" else { return nil }
        let path = url.pathComponents.filter { $0 != "/" }
        guard path.count >= 2, let kind = kind(for: path[0]) else { return nil }
        let id = path[1].split(separator: "?").first.map(String.init) ?? path[1]
        guard !id.isEmpty else { return nil }
        return ("spotify:\(kind.rawValue):\(id)", kind)
    }

    private static func kind(for value: String) -> SpotifyLink.Kind? {
        switch value.lowercased() {
        case "track": .track
        case "playlist": .playlist
        default: nil
        }
    }

    private func persist() throws {
        UserDefaults.standard.set(try JSONEncoder().encode(links), forKey: defaultsKey)
    }
}
