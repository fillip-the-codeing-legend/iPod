import Foundation
import Combine

struct MusicTrack: Identifiable, Codable, Equatable {
    enum Location: Codable, Equatable {
        case copied(relativePath: String)
        case external(bookmark: Data)
    }

    let id: UUID
    let title: String
    let fileExtension: String
    let location: Location
}

@MainActor
final class MusicLibrary: ObservableObject {
    @Published private(set) var tracks: [MusicTrack] = []

    private let defaultsKey = "library.tracks.v1"
    private let fileManager = FileManager.default

    init() {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let saved = try? JSONDecoder().decode([MusicTrack].self, from: data) else { return }
        tracks = saved
    }

    func importTrack(from sourceURL: URL, copyIntoApp: Bool) throws {
        let hasScopedAccess = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if hasScopedAccess { sourceURL.stopAccessingSecurityScopedResource() }
        }

        let id = UUID()
        let suffix = sourceURL.pathExtension
        let location: MusicTrack.Location

        if copyIntoApp {
            let folder = try libraryFolder()
            let filename = suffix.isEmpty ? id.uuidString : "\(id.uuidString).\(suffix)"
            let destination = folder.appendingPathComponent(filename)
            try fileManager.copyItem(at: sourceURL, to: destination)
            location = .copied(relativePath: filename)
        } else {
            let bookmark = try sourceURL.bookmarkData()
            location = .external(bookmark: bookmark)
        }

        let track = MusicTrack(
            id: id,
            title: sourceURL.deletingPathExtension().lastPathComponent,
            fileExtension: suffix.uppercased(),
            location: location
        )
        tracks.append(track)
        try persist()
    }

    func url(for track: MusicTrack) throws -> (url: URL, needsSecurityScope: Bool) {
        switch track.location {
        case .copied(let relativePath):
            let folder = try libraryFolder()
            return (folder.appendingPathComponent(relativePath), false)
        case .external(let bookmark):
            var isStale = false
            let url = try URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &isStale)
            guard !isStale else {
                throw NSError(domain: "MusicLibrary", code: 1, userInfo: [NSLocalizedDescriptionKey: "Tilgangen til originalfilen er utløpt. Importer filen på nytt."])
            }
            return (url, true)
        }
    }

    private func libraryFolder() throws -> URL {
        let documents = try fileManager.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let folder = documents.appendingPathComponent("Music", isDirectory: true)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private func persist() throws {
        let data = try JSONEncoder().encode(tracks)
        UserDefaults.standard.set(data, forKey: defaultsKey)
    }
}
