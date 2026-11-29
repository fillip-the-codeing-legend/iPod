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

enum PlayerPalette {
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
    case spotify = "Spotify"
    case settings = "Innstillinger"

    var id: String { rawValue }
}

struct ContentView: View {
    @AppStorage("playerTheme") private var playerTheme = ""
    @State private var selection: PlayerMenu = .music
    @State private var openedSection: PlayerMenu?
    @State private var selectedTrackID: UUID?
    @State private var selectedPlaylistID: UUID?
    @State private var selectedSettingIndex = 0
    @State private var showingPlaylistTracks = false
    @State private var showingAccountDeletionConfirmation = false
    @StateObject private var accountManager = GoogleAccount()
    @StateObject private var library = MusicLibrary()
    @StateObject private var playback = MusicPlaybackController()
    @StateObject private var playlistLibrary = PlaylistLibrary()
    @StateObject private var spotifyLinks = SpotifyLinkLibrary()
    @StateObject private var spotify = SpotifyPlaybackController()
    @StateObject private var spotifyAPI = SpotifyWebAPIController()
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
            if accountManager.isRestoring {
                ProgressView("Starter iPod …")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(PlayerPalette.paper.ignoresSafeArea())
            } else if accountManager.user == nil && !accountManager.isGuestSession {
                GoogleSignInScreen(account: accountManager)
            } else {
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
            }
        }
        .preferredColorScheme(.light)
        .tint(PlayerPalette.blue)
        .confirmationDialog("Velg fargetema", isPresented: Binding(get: { playerTheme.isEmpty }, set: { _ in })) {
            ForEach(PlayerTheme.allCases) { theme in
                Button(theme.rawValue) { playerTheme = theme.rawValue }
            }
        }
        .onOpenURL {
            accountManager.handle($0)
            spotify.handleCallback($0)
        }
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
        }
        .alert("Kunne ikke importere", isPresented: Binding(
            get: { importError != nil },
            set: { if !$0 { importError = nil } }
        )) {
            Button("OK", role: .cancel) { importError = nil }
        } message: {
            Text(importError ?? "Prøv filen på nytt.")
        }
        .alert("Slette iPod-kontoen?", isPresented: $showingAccountDeletionConfirmation) {
            Button("Slett konto", role: .destructive) { accountManager.deleteAccount() }
            Button("Avbryt", role: .cancel) { }
        } message: {
            Text("Dette fjerner iPod-kontoen fra denne appen og kobler fra Google.")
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
                                let playlist = try playlistLibrary.createPlaylist(named: newPlaylistName)
                                selectedPlaylistID = playlist.id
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
        .sheet(isPresented: $showingPlaylistTracks) {
            NavigationStack {
                Group {
                    if let playlist = playlistLibrary.playlists.first(where: { $0.id == selectedPlaylistID }) {
                        List(library.tracks) { track in
                            Button {
                                do {
                                    if playlist.trackIDs.contains(track.id) {
                                        try playlistLibrary.removeTrack(id: track.id, from: playlist.id)
                                    } else {
                                        try playlistLibrary.add(track, to: playlist.id)
                                    }
                                } catch {
                                    importError = error.localizedDescription
                                }
                            } label: {
                                HStack {
                                    Text(track.title)
                                        .lineLimit(1)
                                    Spacer()
                                    if playlist.trackIDs.contains(track.id) {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(PlayerPalette.blue)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    } else {
                        Text("Ingen spor tilgjengelig").foregroundStyle(.secondary)
                    }
                }
                .navigationTitle(playlistLibrary.playlists.first(where: { $0.id == selectedPlaylistID })?.name ?? "Spilleliste")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Ferdig") { showingPlaylistTracks = false }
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
                Spacer(minLength: 0)
                if openedSection == .settings && !accountManager.isGuestSession {
                    Menu {
                        Text(accountManager.displayName)
                        Button("Logg ut", systemImage: "rectangle.portrait.and.arrow.right") {
                            accountManager.signOut()
                        }
                        Button(role: .destructive) {
                            showingAccountDeletionConfirmation = true
                        } label: {
                            Label("Slett konto", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "person.crop.circle")
                            .font(.system(size: 17, weight: .medium))
                    }
                    .accessibilityLabel("Kontovalg")
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(height: 46)
            .background(PlayerPalette.blue, in: RoundedRectangle(cornerRadius: 13))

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
                            .padding(.horizontal, 14)
                            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                            .background(selection == item ? PlayerPalette.blue : .clear, in: RoundedRectangle(cornerRadius: 11))
                            .contentShape(Rectangle())
                            .padding(.horizontal, 8)
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.top, 8)
                .background(.white.opacity(0.88))
            }
        }
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(PlayerPalette.ink.opacity(0.12), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.12), radius: 16, y: 7)
    }

    @ViewBuilder
    private func sectionContent(for section: PlayerMenu) -> some View {
        if accountManager.isGuestSession && section != .music {
            VStack(spacing: 10) {
                Spacer()
                Image(systemName: "lock.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(PlayerPalette.blue)
                Text("Full tilgang krever konto")
                    .font(.system(size: 14, weight: .semibold))
                Text("Logg inn med Google for å bruke alle funksjonene.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Logg inn med Google") { accountManager.signOut() }
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(PlayerPalette.blue, in: RoundedRectangle(cornerRadius: 9))
                    .foregroundStyle(.white)
                Spacer()
            }.frame(maxWidth: .infinity).background(.white.opacity(0.88))
        } else if section == .music {
            VStack(spacing: 0) {
                if accountManager.isGuestSession {
                    List(GuestTrack.samples, id: \.title) { track in
                        HStack(spacing: 10) {
                            Image(systemName: "music.note")
                                .foregroundStyle(PlayerPalette.blue)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(track.title).font(.system(size: 14, weight: .medium))
                                Text(track.artist).font(.system(size: 10)).foregroundStyle(.secondary)
                            }
                        }
                        .frame(minHeight: 48, alignment: .leading)
                        .listRowBackground(Color.white.opacity(0.88))
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                } else if library.tracks.isEmpty {
                    Spacer()
                    Image(systemName: "music.note.list")
                        .font(.system(size: 30, weight: .light))
                        .foregroundStyle(PlayerPalette.blue)
                    Text("Biblioteket er tomt")
                        .font(.system(size: 16, weight: .semibold))
                        .padding(.top, 8)
                    Spacer()
                } else {
                    ScrollViewReader { proxy in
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
                        .id(track.id)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .onChange(of: selectedTrackID) { id in
                        guard let id else { return }
                        withAnimation(.easeInOut(duration: 0.15)) {
                            proxy.scrollTo(id, anchor: .center)
                        }
                    }
                    }
                }
                if !accountManager.isGuestSession {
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
                    Text("Ingen låt spilles")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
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
                    ScrollViewReader { proxy in
                    List(playlistLibrary.playlists) { playlist in
                        Button {
                            selectedPlaylistID = playlist.id
                        } label: {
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
                            .frame(minHeight: 48)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(selectedPlaylistID == playlist.id ? PlayerPalette.blue.opacity(0.12) : Color.white.opacity(0.88))
                        .id(playlist.id)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .onChange(of: selectedPlaylistID) { id in
                        guard let id else { return }
                        withAnimation(.easeInOut(duration: 0.15)) {
                            proxy.scrollTo(id, anchor: .center)
                        }
                    }
                    }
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
        } else if section == .spotify {
            SpotifyImporterView(api: spotifyAPI, playback: playback, spotify: spotify, spotifyLinks: spotifyLinks)
        } else if section == .settings {
            spotifySettings
        } else {
            VStack(spacing: 8) {
                Spacer()
                Image(systemName: "music.note.list")
                    .font(.system(size: 26, weight: .light))
                    .foregroundStyle(PlayerPalette.blue)
                Text("Ingen innhold")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .frame(maxWidth: .infinity)
            .background(.white.opacity(0.88))
        }
    }

    private var spotifySettings: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "paintpalette.fill")
                    .foregroundStyle(PlayerPalette.blue)
                Text("Fargetema").font(.system(size: 12, weight: .semibold))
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
            .padding(.vertical, 5)
            .background(selectedSettingIndex == 0 ? PlayerPalette.blue.opacity(0.10) : .clear, in: RoundedRectangle(cornerRadius: 9))

            Divider().padding(.horizontal, 10)

            HStack(spacing: 6) {
                Image(systemName: "link")
                    .foregroundStyle(PlayerPalette.blue)
                Text("Spotify-lenker")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Text("\(spotifyLinks.links.count) lagret")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)

            HStack(spacing: 6) {
                TextField("Lim inn Spotify-lenke", text: $spotifyLinkInput)
                    .font(.system(size: 12))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .submitLabel(.done)
                    .onSubmit(addSpotifyLink)
                    .padding(.horizontal, 10)
                    .frame(minHeight: 42)
                    .background(.white, in: RoundedRectangle(cornerRadius: 9))
                    .overlay {
                        RoundedRectangle(cornerRadius: 9)
                            .stroke(PlayerPalette.ink.opacity(0.12), lineWidth: 1)
                    }
                Button(action: addSpotifyLink) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 22))
                        .frame(width: 40, height: 42)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Legg til Spotify-lenke")
            }
            .padding(.horizontal, 10)
            .padding(.horizontal, 10)
            .background(selectedSettingIndex == 1 ? PlayerPalette.blue.opacity(0.10) : .clear, in: RoundedRectangle(cornerRadius: 9))

            if let spotifyLinkError {
                Text(spotifyLinkError)
                    .font(.system(size: 10))
                    .foregroundStyle(.red)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
            } else if spotify.isConnected {
                Label("Tilkoblet Spotify", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(PlayerPalette.blue)
                    .padding(.horizontal, 10)
            }

            if spotifyLinks.links.isEmpty {
                Text("Ingen lenker lagt til ennå")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
            } else {
                ScrollViewReader { proxy in
                List {
                    ForEach(spotifyLinks.links.indices, id: \.self) { index in
                        let link = spotifyLinks.links[index]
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
                            .frame(minHeight: 48)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(selectedSettingIndex == index + 2 ? PlayerPalette.blue.opacity(0.10) : Color.white.opacity(0.9))
                        .id(index)
                    }
                    .onDelete(perform: removeSpotifyLinks)
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .onChange(of: selectedSettingIndex) { index in
                    guard index >= 2, spotifyLinks.links.indices.contains(index - 2) else { return }
                    withAnimation(.easeInOut(duration: 0.15)) {
                        proxy.scrollTo(index - 2, anchor: .center)
                    }
                }
                }
            }
        }
        .background(.white.opacity(0.88))
    }

    private var spotifyNowPlaying: some View {
        VStack(spacing: 4) {
            Spacer(minLength: 2)
            Text("Spotify")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Color(red: 0.12, green: 0.68, blue: 0.35))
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
        selectedSettingIndex = 0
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
            guard let track = library.tracks.first(where: { $0.id == selectedTrackID }) ?? library.tracks.first else {
                showingImporter = true
                return
            }
            selectedTrackID = track.id
            spotify.stopPlayback()
            do {
                try playback.play(track, from: library, queue: library.tracks)
            } catch {
                importError = error.localizedDescription
            }
        case .nowPlaying:
            if spotify.trackTitle != nil {
                spotify.togglePlayback()
            } else if playback.currentTrack != nil {
                playback.togglePlayback()
            } else {
                openedSection = .music
            }
        case .playlists:
            guard let playlist = playlistLibrary.playlists.first(where: { $0.id == selectedPlaylistID }) ?? playlistLibrary.playlists.first else {
                showingNewPlaylist = true
                return
            }
            selectedPlaylistID = playlist.id
            showingPlaylistTracks = true
        case .spotify:
            if !spotifyAPI.isAuthorized {
                Task { await spotifyAPI.connectAndLoadPlaylists() }
            }
        case .settings:
            if selectedSettingIndex == 0 {
                let themes = PlayerTheme.allCases
                let current = themes.firstIndex(of: PlayerTheme(rawValue: playerTheme) ?? .blue) ?? 3
                playerTheme = themes[(current + 1) % themes.count].rawValue
            } else if selectedSettingIndex == 1 {
                addSpotifyLink()
            } else if spotifyLinks.links.indices.contains(selectedSettingIndex - 2) {
                playSpotifyLink(spotifyLinks.links[selectedSettingIndex - 2])
            }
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
        switch openedSection {
        case .music:
            guard !library.tracks.isEmpty else { return }
            let current = library.tracks.firstIndex(where: { $0.id == selectedTrackID }) ?? 0
            selectedTrackID = library.tracks[(current + offset + library.tracks.count) % library.tracks.count].id
        case .nowPlaying:
            if spotify.trackTitle != nil {
                spotify.seek(to: spotify.playbackPosition + Double(offset * 5))
            } else {
                playback.seek(to: playback.currentTime + Double(offset * 5))
            }
        case .playlists:
            guard !playlistLibrary.playlists.isEmpty else { return }
            let current = playlistLibrary.playlists.firstIndex(where: { $0.id == selectedPlaylistID }) ?? 0
            selectedPlaylistID = playlistLibrary.playlists[(current + offset + playlistLibrary.playlists.count) % playlistLibrary.playlists.count].id
        case .spotify:
            break
        case .settings:
            let count = 2 + spotifyLinks.links.count
            selectedSettingIndex = (selectedSettingIndex + offset + count) % count
        case nil:
            break
        }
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

private struct GuestTrack {
    let title: String
    let artist: String

    static let samples = [
        GuestTrack(title: "Blinding Lights", artist: "The Weeknd"),
        GuestTrack(title: "Shape of You", artist: "Ed Sheeran"),
        GuestTrack(title: "Flowers", artist: "Miley Cyrus"),
        GuestTrack(title: "As It Was", artist: "Harry Styles"),
        GuestTrack(title: "Bad Guy", artist: "Billie Eilish")
    ]
}

#Preview {
    ContentView()
}
