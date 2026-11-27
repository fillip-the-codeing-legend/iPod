import SwiftUI
import UniformTypeIdentifiers

private enum PlayerPalette {
    static let paper = Color(red: 0.91, green: 0.91, blue: 0.87)
    static let ink = Color(red: 0.10, green: 0.11, blue: 0.12)
    static let blue = Color(red: 0.13, green: 0.39, blue: 0.72)
}

private enum PlayerMenu: String, CaseIterable, Identifiable {
    case nowPlaying = "Spilles nå"
    case music = "Musikk"
    case playlists = "Spillelister"
    case settings = "Innstillinger"

    var id: String { rawValue }
}

struct ContentView: View {
    @State private var selection: PlayerMenu = .music
    @State private var openedSection: PlayerMenu?
    @State private var selectedTrackID: UUID?
    @StateObject private var library = MusicLibrary()
    @StateObject private var playback = MusicPlaybackController()
    @StateObject private var playlistLibrary = PlaylistLibrary()
    @State private var showingImporter = false
    @State private var showingNewPlaylist = false
    @State private var newPlaylistName = ""
    @State private var pendingImport: URL?
    @State private var importError: String?

    var body: some View {
        ZStack {
            PlayerPalette.paper.ignoresSafeArea()

            VStack(spacing: 22) {
                screen
                    .padding(.horizontal, 26)
                    .padding(.top, 32)

                ClickWheel(selection: Binding(
                    get: { selection.rawValue },
                    set: { value in selection = PlayerMenu(rawValue: value) ?? .music }
                ), items: PlayerMenu.allCases.map(\.rawValue),
                    onSelect: selectCurrentItem,
                    onMenu: returnToMenu,
                    onPrevious: { skipTrack(by: -1) },
                    onPlayPause: playback.togglePlayback,
                    onNext: { skipTrack(by: 1) },
                    onRotate: rotateWheel)
                    .frame(width: 290, height: 290)
                    .padding(.bottom, 18)
            }
        }
        .preferredColorScheme(.light)
        .tint(PlayerPalette.blue)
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
                            .frame(height: 38)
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
        .frame(height: 250)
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
                        .padding(.vertical, 10)
                        .background(PlayerPalette.blue)
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
            .background(.white.opacity(0.88))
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
                            .frame(width: 42, height: 38)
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
                        .padding(.vertical, 10)
                        .background(PlayerPalette.blue)
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
            .background(.white.opacity(0.88))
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
            do {
                try playback.play(track, from: library, queue: library.tracks)
            } catch {
                importError = error.localizedDescription
            }
        case .nowPlaying:
            playback.togglePlayback()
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
