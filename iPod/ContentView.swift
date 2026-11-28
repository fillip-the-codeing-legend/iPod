import SwiftUI
import UniformTypeIdentifiers

private enum PlayerTheme: String, CaseIterable, Identifiable {
    case pink = "Rosa", purple = "Lilla", green = "Grønn", blue = "Blå"
    case navy = "Marineblå", orange = "Oransje", yellow = "Gul", red = "Rød"
    var id: String { rawValue }
    var color: Color {
        switch self {
        case .pink: Color(red: 0.82, green: 0.25, blue: 0.48)
        case .purple: Color(red: 0.48, green: 0.31, blue: 0.76)
        case .green: Color(red: 0.16, green: 0.52, blue: 0.36)
        case .blue: Color(red: 0.13, green: 0.39, blue: 0.72)
        case .navy: Color(red: 0.10, green: 0.20, blue: 0.40)
        case .orange: Color(red: 0.84, green: 0.36, blue: 0.12)
        case .yellow: Color(red: 0.76, green: 0.57, blue: 0.05)
        case .red: Color(red: 0.75, green: 0.18, blue: 0.20)
        }
    }
}

private enum PlayerPalette {
    static var paper = Color(red: 0.91, green: 0.91, blue: 0.87)
    static let ink = Color(red: 0.10, green: 0.11, blue: 0.12)
    static var blue: Color {
        PlayerTheme(rawValue: UserDefaults.standard.string(forKey: "playerTheme") ?? "Blå")?.color ?? PlayerTheme.blue.color
    }
}

private enum PlayerMenu: String, CaseIterable, Identifiable {
    case nowPlaying = "Spilles nå"
    case music = "Musikk"
    case playlists = "Spillelister"
    case settings = "Innstillinger"

    var id: String { rawValue }
}

struct ContentView: View {
    @AppStorage("playerTheme") private var playerTheme = ""
    @State private var selection: PlayerMenu = .music
    @State private var openedSection: PlayerMenu?
    @State private var selectedTrackID: UUID?
    @StateObject private var library = MusicLibrary()
    @StateObject private var playback = MusicPlaybackController()
    @StateObject private var playlistLibrary = PlaylistLibrary()
    @StateObject private var spotifyLinks = SpotifyLinkLibrary()
    @StateObject private var spotify = SpotifyPlaybackController()
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingImporter = false
    @State private var showingNewPlaylist = false
    @State private var newPlaylistName = ""
    @State private var pendingImport: URL?
    @State private var importError: String?
    @State private var spotifyLinkInput = ""
    @State private var spotifyLinkError: String?

    var body: some View {
        ZStack {
            PlayerPalette.paper.ignoresSafeArea()

            GeometryReader { geometry in
                let wheelSize = min(geometry.size.width * 0.82, geometry.size.height * 0.46)
                VStack(spacing: geometry.size.height * 0.035) {
                    screen
                        .frame(height: geometry.size.height * 0.40)
                        .padding(.horizontal, geometry.size.width * 0.07)

                    ClickWheel(selection: Binding(
                    get: { selection.rawValue },
                    set: { value in selection = PlayerMenu(rawValue: value) ?? .music }
                ), items: PlayerMenu.allCases.map(\.rawValue),
                    onSelect: selectCurrentItem,
                    onMenu: returnToMenu,
                    onPrevious: { skipTrack(by: -1) },
                    onPlayPause: {
                        if spotify.trackTitle != nil { spotify.togglePlayback() }
                        else { playback.togglePlayback() }
                    },
                    onNext: { skipTrack(by: 1) },
                    onRotate: rotateWheel)
                        .frame(width: wheelSize, height: wheelSize)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .preferredColorScheme(.light)
        .tint(PlayerPalette.blue)
        .confirmationDialog("Velg fargetema", isPresented: Binding(get: { playerTheme.isEmpty }, set: { _ in })) {
            ForEach(PlayerTheme.allCases) { theme in
                Button(theme.rawValue) { playerTheme = theme.rawValue }
            }
        } message: {
            Text("Velg fargen du vil bruke i iPod-spilleren.")
        }
        .onOpenURL { spotify.handleCallback($0) }
        .onChange(of: scenePhase) { phase in spotify.sceneChanged(phase) }
        .onChange(of: spotify.trackURI) { uri in
            guard let uri, let title = spotify.trackTitle else { return }
            spotifyLinks.updateTitle(for: uri, title: title)
        }
        .onChange(of: spotify.contextURI) { uri in
            guard let uri, let title = spotify.contextTitle else { return }
            spotifyLinks.updateTitle(for: uri, title: title)
        }
        .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.audio]) { result in
            switch result {
            case .success(let url): pendingImport = url
            case .failure(let error): importError = error.localizedDescription
            }
        }
        .confirmationDialog("Hvordan vil du lagre musikken?", isPresented: Binding(
            get: { pendingImport != nil },
            set: { if !$0 { pendingImport = nil } }
        ), titleVisibility: .visible) {
            Button("Kopier til iPod") { importPending(copyIntoApp: true) }
            Button("Spill fra valgt plassering") { importPending(copyIntoApp: false) }
            Button("Avbryt", role: .cancel) { pendingImport = nil }
        } message: {
            Text("Du kan velge lagringsmåte for hver fil.")
        }
        .alert("Kunne ikke importere", isPresented: Binding(
            get: { importError != nil },
            set: { if !$0 { importError = nil } }
        )) {
            Button("OK", role: .cancel) { importError = nil }
        } message: {
            Text(importError ?? "Prøv filen på nytt.")
        }
        .sheet(isPresented: $showingNewPlaylist) {
            NavigationStack {
                Form {
                    TextField("Navn", text: $newPlaylistName)
                        .submitLabel(.done)
                }
                .navigationTitle("Ny spilleliste")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Avbryt") {
                            newPlaylistName = ""
                            showingNewPlaylist = false
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Opprett") {
                            do {
                                try playlistLibrary.createPlaylist(named: newPlaylistName)
                                newPlaylistName = ""
                                showingNewPlaylist = false
                            } catch {
                                importError = error.localizedDescription
                            }
                        }
                    }
                }
            }
        }
    }

    private var screen: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                if openedSection != nil {
                    Button {
                        openedSection = nil
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Tilbake til menyen")
                } else {
                    Image(systemName: "music.note")
                        .font(.system(size: 13, weight: .bold))
                }
                Text(openedSection?.rawValue ?? "iPod")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                Spacer()
                Image(systemName: "battery.75percent")
                    .font(.system(size: 15, weight: .medium))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .frame(height: 34)
            .background(PlayerPalette.blue)

            if let openedSection {
                sectionContent(for: openedSection)
            } else {
                VStack(spacing: 0) {
                    ForEach(PlayerMenu.allCases) { item in
                        Button {
                            selection = item
                            activateSelection()
                        } label: {
                            HStack {
                                Text(item.rawValue)
                                    .font(.system(size: 17, weight: selection == item ? .semibold : .regular))
                                Spacer()
                                if selection == item {
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 13, weight: .bold))
                                }
                            }
                            .foregroundStyle(selection == item ? .white : PlayerPalette.ink)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 48)
                            .background(selection == item ? PlayerPalette.blue : .clear)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 0)
                    HStack(spacing: 6) {
                        Image(systemName: "music.note")
                        Text("Biblioteket er klart for musikk")
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 12)
                }
                .padding(.top, 8)
                .background(.white.opacity(0.88))
            }
        }
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .overlay {
            RoundedRectangle(cornerRadius: 7)
                .stroke(PlayerPalette.ink.opacity(0.18), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.18), radius: 12, y: 5)
    }

    private func sectionContent(for section: PlayerMenu) -> some View {
        if section == .music {
            VStack(spacing: 0) {
                if library.tracks.isEmpty {
                    Spacer()
                    Image(systemName: "music.note.list")
                        .font(.system(size: 30, weight: .light))
                        .foregroundStyle(PlayerPalette.blue)
                    Text("Biblioteket er tomt")
                        .font(.system(size: 16, weight: .semibold))
                        .padding(.top, 8)
                    Spacer()
                } else {
                    List(library.tracks) { track in
                        Button {
                            spotify.stopPlayback()
                            selectedTrackID = track.id
                            do {
                                try playback.play(track, from: library, queue: library.tracks)
                            } catch {
                                importError = error.localizedDescription
                            }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: playback.currentTrack?.id == track.id && playback.isPlaying ? "speaker.wave.2.fill" : "music.note")
                                    .foregroundStyle(PlayerPalette.blue)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(track.title).font(.system(size: 14, weight: .medium)).lineLimit(1)
                                    Text(track.fileExtension.isEmpty ? "Lydfil" : track.fileExtension)
                                        .font(.system(size: 10)).foregroundStyle(.secondary)
                                }
                            }
                            .foregroundStyle(selectedTrackID == track.id ? .white : PlayerPalette.ink)
                                .frame(minHeight: 52, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(selectedTrackID == track.id ? PlayerPalette.blue : Color.white.opacity(0.88))
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
                Button {
                    showingImporter = true
                } label: {
                    Label("Importer fra Filer", systemImage: "plus")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .frame(minHeight: 48)
                        .background(PlayerPalette.blue)
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
            .background(.white.opacity(0.88))
        } else if section == .nowPlaying, spotify.trackTitle != nil {
            spotifyNowPlaying
        } else if section == .nowPlaying {
            VStack(spacing: 12) {
                Spacer()
                Image(systemName: playback.currentTrack == nil ? "waveform" : "music.note")
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(PlayerPalette.blue)
                Text(playback.currentTrack?.title ?? "Ingen låt spilles")
                    .font(.system(size: 16, weight: .semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 14)
                if playback.currentTrack != nil {
                    Slider(value: Binding(
                        get: { playback.currentTime },
                        set: { playback.seek(to: $0) }
                    ), in: 0...max(playback.duration, 1))
                    .padding(.horizontal, 18)
                    HStack {
                        Text(timeLabel(playback.currentTime))
                        Spacer()
                        Text(timeLabel(playback.duration))
                    }
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 20)
                    Button {
                        playback.togglePlayback()
                    } label: {
                        Image(systemName: playback.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 18, weight: .bold))
                            .frame(width: 48, height: 48)
                            .background(PlayerPalette.blue)
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(playback.isPlaying ? "Pause" : "Spill av")
                } else {
                    Text("Velg et spor i biblioteket for å spille musikk.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                Spacer()
            }
            .frame(maxWidth: .infinity)
            .background(.white.opacity(0.88))
        } else if section == .playlists {
            VStack(spacing: 0) {
                if playlistLibrary.playlists.isEmpty {
                    Spacer()
                    Image(systemName: "music.note.list")
                        .font(.system(size: 30, weight: .light))
                        .foregroundStyle(PlayerPalette.blue)
                    Text("Ingen spillelister ennå")
                        .font(.system(size: 16, weight: .semibold))
                        .padding(.top, 8)
                    Spacer()
                } else {
                    List(playlistLibrary.playlists) { playlist in
                        HStack(spacing: 10) {
                            Image(systemName: "music.note.list")
                                .foregroundStyle(PlayerPalette.blue)
                            Text(playlist.name)
                                .font(.system(size: 14, weight: .medium))
                            Spacer()
                            Text("\(playlist.trackIDs.count)")
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        .listRowBackground(Color.white.opacity(0.88))
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
                Button {
                    showingNewPlaylist = true
                } label: {
                    Label("Ny spilleliste", systemImage: "plus")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .frame(minHeight: 48)
                        .background(PlayerPalette.blue)
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
            .background(.white.opacity(0.88))
        } else if section == .settings {
            spotifySettings
        } else {
            VStack(spacing: 8) {
                Spacer()
                Image(systemName: "music.note.list")
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(PlayerPalette.blue)
                Text("Denne delen bygges i neste steg.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .frame(maxWidth: .infinity)
            .background(.white.opacity(0.88))
        }
    }

    private var spotifySettings: some View {
        VStack(spacing: 3) {
            HStack(spacing: 7) {
                Text("Fargetema").font(.system(size: 11, weight: .semibold))
                Spacer(minLength: 2)
                Picker("Fargetema", selection: $playerTheme) {
                    ForEach(PlayerTheme.allCases) { theme in
                        Text(theme.rawValue).tag(theme.rawValue)
                    }
                }
                .labelsHidden()
                .accessibilityLabel("Fargetema")
            }
            .padding(.horizontal, 10)
            .padding(.top, 5)

            HStack(spacing: 6) {
                TextField("Lim inn Spotify-lenke", text: $spotifyLinkInput)
                    .font(.system(size: 12))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .submitLabel(.done)
                    .onSubmit(addSpotifyLink)
                Button(action: addSpotifyLink) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 21))
                        .frame(width: 48, height: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Legg til Spotify-lenke")
            }
            .padding(.horizontal, 10)
            .padding(.top, 7)

            Text(spotifyLinkError ?? spotify.statusMessage)
                .font(.system(size: 9))
                .foregroundStyle(spotifyLinkError == nil ? Color.secondary : Color.red)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)

            if spotifyLinks.links.isEmpty {
                Spacer(minLength: 4)
                Image(systemName: "link")
                    .font(.system(size: 24, weight: .light))
                    .foregroundStyle(PlayerPalette.blue)
                Text("Legg til en Spotify-sang eller spilleliste")
                    .font(.system(size: 11, weight: .medium))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
                Spacer(minLength: 4)
            } else {
                List {
                    ForEach(spotifyLinks.links) { link in
                        Button {
                            playSpotifyLink(link)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: link.kind == .track ? "music.note" : "music.note.list")
                                    .foregroundStyle(PlayerPalette.blue)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(link.title)
                                        .font(.system(size: 12, weight: .medium))
                                        .lineLimit(1)
                                    Text(link.kind == .track ? "Spotify-sang" : "Spotify-spilleliste")
                                        .font(.system(size: 9))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if spotify.trackURI == link.uri || spotify.contextURI == link.uri {
                                    Image(systemName: spotify.isPaused ? "pause.fill" : "speaker.wave.2.fill")
                                        .font(.system(size: 10))
                                        .foregroundStyle(PlayerPalette.blue)
                                } else {
                                    Image(systemName: "play.fill")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .foregroundStyle(PlayerPalette.ink)
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.white.opacity(0.9))
                    }
                    .onDelete(perform: removeSpotifyLinks)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .background(.white.opacity(0.88))
    }

    private var spotifyNowPlaying: some View {
        VStack(spacing: 4) {
            Spacer(minLength: 2)
            if let spotifyURL = spotify.trackURI.flatMap(spotifyWebURL(from:)) {
                Link(destination: spotifyURL) { spotifyArtwork }
            } else {
                spotifyArtwork
            }

            if let spotifyURL = spotify.trackURI.flatMap(spotifyWebURL(from:)) {
                Link(destination: spotifyURL) {
                    VStack(spacing: 1) {
                        Text(spotify.trackTitle ?? "Spotify")
                            .font(.system(size: 14, weight: .semibold))
                            .lineLimit(1)
                        Text(spotify.artistName ?? spotify.albumName ?? "")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .foregroundStyle(PlayerPalette.ink)
                }
            } else {
                Text(spotify.trackTitle ?? "Spotify")
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
            }

            Slider(value: Binding(
                get: { spotify.playbackPosition },
                set: { spotify.seek(to: $0) }
            ), in: 0...max(spotify.trackDuration, 1))
            .padding(.horizontal, 16)

            HStack(spacing: 28) {
                Button { spotify.skip(by: -1) } label: {
                    Image(systemName: "backward.end.fill")
                        .frame(width: 48, height: 48)
                        .contentShape(Rectangle())
                }
                Button { spotify.togglePlayback() } label: {
                    Image(systemName: spotify.isPaused ? "play.fill" : "pause.fill")
                        .font(.system(size: 15, weight: .bold))
                        .frame(width: 48, height: 48)
                        .background(PlayerPalette.blue)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                Button { spotify.skip(by: 1) } label: {
                    Image(systemName: "forward.end.fill")
                        .frame(width: 48, height: 48)
                        .contentShape(Rectangle())
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(PlayerPalette.blue)
            Spacer(minLength: 2)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
        .background(.white.opacity(0.88))
    }

    private var spotifyArtwork: some View {
        Group {
            if let artwork = spotify.artwork {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: 28, weight: .light))
                    .foregroundStyle(PlayerPalette.blue)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(PlayerPalette.paper)
            }
        }
        .frame(width: 68, height: 68)
        .clipShape(RoundedRectangle(cornerRadius: 5))
    }

    private func activateSelection() {
        openedSection = selection
    }

    private func importPending(copyIntoApp: Bool) {
        guard let url = pendingImport else { return }
        pendingImport = nil
        do {
            try library.importTrack(from: url, copyIntoApp: copyIntoApp)
            selectedTrackID = library.tracks.last?.id
        } catch {
            importError = error.localizedDescription
        }
    }

    private func addSpotifyLink() {
        do {
            try spotifyLinks.add(spotifyLinkInput)
            spotifyLinkInput = ""
            spotifyLinkError = nil
        } catch {
            spotifyLinkError = error.localizedDescription
        }
    }

    private func removeSpotifyLinks(at offsets: IndexSet) {
        let linksToRemove = offsets.map { spotifyLinks.links[$0] }
        for link in linksToRemove {
            try? spotifyLinks.remove(link)
        }
    }

    private func playSpotifyLink(_ link: SpotifyLink) {
        playback.stop()
        spotify.play(link)
    }

    private func spotifyWebURL(from uri: String) -> URL? {
        let parts = uri.split(separator: ":")
        guard parts.count == 3, parts[0] == "spotify" else { return nil }
        return URL(string: "https://open.spotify.com/\(parts[1])/\(parts[2])")
    }

    private func timeLabel(_ time: TimeInterval) -> String {
        guard time.isFinite else { return "0:00" }
        let seconds = max(0, Int(time))
        return "\(seconds / 60):\(String(format: "%02d", seconds % 60))"
    }

    private func selectCurrentItem() {
        guard let openedSection else {
            activateSelection()
            return
        }
        switch openedSection {
        case .music:
            guard let track = library.tracks.first(where: { $0.id == selectedTrackID }) ?? library.tracks.first else { return }
            selectedTrackID = track.id
            spotify.stopPlayback()
            do {
                try playback.play(track, from: library, queue: library.tracks)
            } catch {
                importError = error.localizedDescription
            }
        case .nowPlaying:
            if spotify.trackTitle != nil { spotify.togglePlayback() }
            else { playback.togglePlayback() }
        case .playlists, .settings:
            break
        }
    }

    private func returnToMenu() {
        if openedSection != nil {
            openedSection = nil
        } else {
            selection = .music
        }
    }

    private func rotateWheel(_ offset: Int) {
        guard let openedSection else {
            let items = PlayerMenu.allCases
            guard let current = items.firstIndex(of: selection) else { return }
            selection = items[(current + offset + items.count) % items.count]
            return
        }
        guard openedSection == .music, !library.tracks.isEmpty else { return }
        let current = library.tracks.firstIndex(where: { $0.id == selectedTrackID }) ?? 0
        let next = (current + offset + library.tracks.count) % library.tracks.count
        selectedTrackID = library.tracks[next].id
    }

    private func skipTrack(by offset: Int) {
        if spotify.trackTitle != nil {
            spotify.skip(by: offset)
            return
        }
        do {
            try playback.skip(by: offset, from: library)
            selectedTrackID = playback.currentTrack?.id
        } catch {
            importError = error.localizedDescription
        }
    }
}

#Preview {
    ContentView()
}
