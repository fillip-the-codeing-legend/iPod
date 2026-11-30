import SwiftUI

struct SpotifyImporterView: View {
    @ObservedObject var api: SpotifyWebAPIController
    @ObservedObject var playback: MusicPlaybackController
    @ObservedObject var spotify: SpotifyPlaybackController
    @ObservedObject var spotifyLinks: SpotifyLinkLibrary

    @State private var linkInput = ""
    @State private var openedPlaylist: SpotifyPlaylist?
    @State private var playlistEntries: [SpotifyPlaylistEntry] = []
    @State private var openedTrack: SpotifyPlayableItem?

    var body: some View {
        VStack(spacing: 7) {
            header

            if !api.isAuthorized {
                signInPrompt
            } else if api.isLoading && playlistEntries.isEmpty {
                Spacer()
                ProgressView("Henter sanger …")
                    .font(.system(size: 10))
                Spacer()
            } else {
                linkImporter
                if let error = api.errorMessage {
                    Text(error)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let openedTrack {
                    trackDetail(openedTrack)
                } else if let openedPlaylist {
                    playlistDetail(openedPlaylist)
                } else {
                    playlistLibrary
                }
            }
        }
        .padding(.bottom, 4)
        .background(.white.opacity(0.88))
        .task {
            if api.isAuthorized && api.playlists.isEmpty {
                try? await api.refreshPlaylists()
            }
        }
        .onChange(of: api.isAuthorized) { authorized in
            if !authorized {
                openedPlaylist = nil
                openedTrack = nil
                playlistEntries = []
            }
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Image(systemName: "waveform.circle.fill")
                .foregroundStyle(Color(red: 0.12, green: 0.68, blue: 0.35))
            Text("Spotify")
                .font(.system(size: 12, weight: .bold))
            Text("– spillelister og sanger")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if api.isAuthorized {
                Text(spotify.statusMessage)
                    .font(.system(size: 8))
                    .foregroundStyle(spotify.statusMessage.localizedCaseInsensitiveContains("feil") ? Color.red : Color.gray)
                    .lineLimit(1)
                Button {
                    Task { try? await api.refreshPlaylists() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(api.isLoading)
                .accessibilityLabel("Oppdater Spotify-spillelister")

                Menu {
                    Button {
                        api.disconnect()
                        spotifyLinks.removeAll()
                        spotify.stopPlayback()
                    } label: {
                        Label("Koble fra Spotify", systemImage: "xmark.circle")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Spotify-valg")
            }
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(PlayerPalette.ink)
        .padding(.horizontal, 9)
        .padding(.top, 4)
    }

    private var signInPrompt: some View {
        VStack(spacing: 6) {
            Image(systemName: "music.note.list")
                .font(.system(size: 22, weight: .light))
                .foregroundStyle(PlayerPalette.blue)
            Text("Koble til Spotify")
                .font(.system(size: 13, weight: .semibold))
            Text("Se spillelistene dine her. Spotify-appen spiller av musikken.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 18)
            Button {
                Task { await api.connectAndLoadPlaylists() }
            } label: {
                Label(api.isLoading ? "Kobler til …" : "Logg inn med Spotify", systemImage: "person.crop.circle.badge.checkmark")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 40)
                    .background(PlayerPalette.blue, in: RoundedRectangle(cornerRadius: 9))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .disabled(api.isLoading)
            .padding(.horizontal, 12)
            if let error = api.errorMessage {
                Text(error)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, 4)
    }

    private var linkImporter: some View {
        HStack(spacing: 5) {
            TextField("Lim inn Spotify-lenke", text: $linkInput)
                .font(.system(size: 11))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .submitLabel(.go)
                .onSubmit(openPastedLink)
                .padding(.horizontal, 9)
                .frame(minHeight: 38)
                .background(PlayerPalette.paper.opacity(0.7), in: RoundedRectangle(cornerRadius: 8))
            Button(action: openPastedLink) {
                Image(systemName: "arrow.right.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(PlayerPalette.blue)
                    .frame(width: 36, height: 38)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(api.isLoading || linkInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityLabel("Åpne Spotify-lenke")
        }
        .padding(.horizontal, 9)
        .overlay(alignment: .bottomLeading) {
            if api.isLoading {
                ProgressView()
                    .controlSize(.mini)
                    .padding(.leading, 9)
                    .offset(y: 15)
            }
        }
    }

    private var playlistLibrary: some View {
        Group {
            if api.isLoading && api.playlists.isEmpty {
                Spacer()
                ProgressView("Henter spillelister …")
                    .font(.system(size: 11))
                Spacer()
            } else if api.playlists.isEmpty {
                Spacer()
                Text("Ingen Spotify-spillelister ennå")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                Text("Lim inn en spillelistelenke ovenfor for å åpne den.")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(api.playlists) { playlist in
                            playlistRow(playlist)
                        }
                    }
                    .padding(.horizontal, 5)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func playlistRow(_ playlist: SpotifyPlaylist) -> some View {
        HStack(spacing: 7) {
            Button {
                openPlaylist(playlist)
            } label: {
                HStack(spacing: 7) {
                    artwork(playlist.artworkURL)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(playlist.name)
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)
                        Text("\(playlist.trackCount) spor · Spotify")
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(PlayerPalette.blue)
                }
                .foregroundStyle(PlayerPalette.ink)
                .contentShape(Rectangle())
                .frame(minHeight: 44)
            }
            .buttonStyle(.plain)

            if let url = playlist.spotifyURL {
                Link(destination: url) {
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 12))
                        .foregroundStyle(PlayerPalette.blue)
                        .frame(width: 32, height: 40)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Åpne \(playlist.name) i Spotify")
            }
        }
        .padding(.horizontal, 5)
        .background(.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 7))
    }

    private func playlistDetail(_ playlist: SpotifyPlaylist) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 5) {
                Button {
                    openedPlaylist = nil
                    playlistEntries = []
                    api.errorMessage = nil
                } label: {
                    Label("Spillelister", systemImage: "chevron.left")
                }
                .font(.system(size: 9, weight: .semibold))
                .buttonStyle(.plain)
                .frame(minHeight: 34)
                Spacer(minLength: 0)
                if let url = playlist.spotifyURL {
                    Link(destination: url) {
                        Label("Spotify", systemImage: "arrow.up.right.square")
                            .font(.system(size: 9, weight: .semibold))
                    }
                }
                Button {
                    startPlayback(uri: playlist.uri, title: playlist.name, kind: .playlist)
                } label: {
                    Label("Spill", systemImage: "play.fill")
                        .font(.system(size: 9, weight: .semibold))
                }
                .buttonStyle(.plain)
                .disabled(playlist.uri.isEmpty)
            }
            .foregroundStyle(PlayerPalette.blue)
            .padding(.horizontal, 9)

            if playlistEntries.isEmpty && !api.isLoading && api.errorMessage == nil {
                Spacer()
                Text(playlist.trackCount == 0 ? "Denne spillelisten er tom." : "Ingen spillelisteelementer er tilgjengelige.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(playlistEntries) { entry in
                            entryRow(entry)
                        }
                    }
                    .padding(.horizontal, 5)
                }
            }
        }
    }

    private func trackDetail(_ track: SpotifyPlayableItem) -> some View {
        VStack(spacing: 6) {
            HStack {
                Button {
                    openedTrack = nil
                    api.errorMessage = nil
                } label: {
                    Label("Tilbake", systemImage: "chevron.left")
                }
                .font(.system(size: 9, weight: .semibold))
                .buttonStyle(.plain)
                Spacer()
                if let url = track.spotifyURL {
                    Link("Spotify", destination: url)
                        .font(.system(size: 9, weight: .semibold))
                }
            }
            .foregroundStyle(PlayerPalette.blue)
            .padding(.horizontal, 9)
            Spacer(minLength: 0)
            HStack(spacing: 9) {
                artwork(track.artworkURL, size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.name ?? "Spotify-sang")
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(2)
                    Text(track.artistLine.isEmpty ? "Spotify" : "\(track.artistLine) · Spotify")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            Button {
                if let uri = track.uri {
                    startPlayback(uri: uri, title: track.name ?? "Spotify-sang", kind: .track)
                }
            } label: {
                Label("Spill i Spotify", systemImage: "play.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 38)
                    .background(PlayerPalette.blue, in: RoundedRectangle(cornerRadius: 8))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .disabled(track.uri == nil)
            .padding(.horizontal, 10)
            Spacer(minLength: 0)
        }
    }

    private func entryRow(_ entry: SpotifyPlaylistEntry) -> some View {
        let item = entry.item
        return HStack(spacing: 7) {
            Button {
                guard entry.canPlay, let uri = item?.uri else { return }
                startPlayback(uri: uri, title: item?.name ?? "Spotify-sang", kind: .track)
            } label: {
                HStack(spacing: 7) {
                    artwork(item?.artworkURL, size: 32)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item?.name ?? "Spor ikke tilgjengelig")
                            .font(.system(size: 10, weight: .medium))
                            .lineLimit(1)
                        let detail = item?.artistLine ?? (entry.isLocal == true ? "Lokal fil" : "Ikke tilgjengelig i Spotify")
                        Text(detail.isEmpty ? "Spotify" : "\(detail) · Spotify")
                            .font(.system(size: 8))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: entry.canPlay ? "play.fill" : "minus.circle")
                        .font(.system(size: 10))
                        .foregroundStyle(entry.canPlay ? PlayerPalette.blue : PlayerPalette.ink.opacity(0.42))
                }
                .foregroundStyle(PlayerPalette.ink)
                .contentShape(Rectangle())
                .frame(minHeight: 39)
            }
            .buttonStyle(.plain)
            .disabled(!entry.canPlay)

            if let url = item?.spotifyURL {
                Link(destination: url) {
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 11))
                        .foregroundStyle(PlayerPalette.blue)
                        .frame(width: 30, height: 38)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Åpne \(item?.name ?? "sang") i Spotify")
            }
        }
        .padding(.horizontal, 5)
        .background(.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 7))
    }

    @ViewBuilder
    private func artwork(_ url: URL?, size: CGFloat = 34) -> some View {
        if let url {
            AsyncImage(url: url) { image in
                image.resizable().scaledToFit()
            } placeholder: {
                Image(systemName: "music.note.list")
                    .foregroundStyle(PlayerPalette.blue)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(width: size, height: size)
            .accessibilityLabel("Spotify-omslag")
        } else {
            Image(systemName: "music.note.list")
                .font(.system(size: 13))
                .foregroundStyle(PlayerPalette.blue)
                .frame(width: size, height: size)
        }
    }

    private func openPlaylist(_ playlist: SpotifyPlaylist) {
        openedPlaylist = playlist
        openedTrack = nil
        playlistEntries = []
        api.errorMessage = nil
        Task {
            do {
                let entries = try await api.playlistItems(for: playlist.id)
                guard openedPlaylist?.id == playlist.id else { return }
                playlistEntries = entries
            } catch {
                api.errorMessage = SpotifyWebAPIController.errorMessage(error)
            }
        }
    }

    private func openPastedLink() {
        guard let target = Self.parseSpotifyLink(linkInput) else {
            api.errorMessage = "Lim inn en gyldig Spotify-lenke til en sang eller spilleliste."
            return
        }
        api.errorMessage = nil
        linkInput = ""
        Task {
            do {
                switch target.kind {
                case .playlist:
                    let playlist = try await api.playlist(with: target.id)
                    openPlaylist(playlist)
                case .track:
                    openedPlaylist = nil
                    playlistEntries = []
                    openedTrack = try await api.track(with: target.id)
                }
            } catch {
                api.errorMessage = SpotifyWebAPIController.errorMessage(error)
            }
        }
    }

    private func startPlayback(uri: String, title: String, kind: SpotifyLink.Kind) {
        playback.stop()
        spotify.play(SpotifyLink(uri: uri, title: title, kind: kind))
    }

    private static func parseSpotifyLink(_ rawValue: String) -> (id: String, kind: SpotifyLink.Kind)? {
        let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = value.split(separator: ":")
        if parts.count == 3, parts[0] == "spotify",
           let kind = SpotifyLink.Kind(rawValue: String(parts[1])),
           isValidID(String(parts[2])) {
            return (String(parts[2]), kind)
        }

        guard let url = URLComponents(string: value)?.url,
              url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              host == "open.spotify.com" || host == "www.open.spotify.com" else { return nil }
        var path = url.pathComponents.filter { $0 != "/" }
        if path.first?.hasPrefix("intl-") == true { path.removeFirst() }
        guard path.count >= 2,
              let kind = SpotifyLink.Kind(rawValue: path[0].lowercased()),
              isValidID(path[1]) else { return nil }
        return (path[1], kind)
    }

    private static func isValidID(_ value: String) -> Bool {
        guard !value.isEmpty, value.count <= 128 else { return false }
        return value.unicodeScalars.allSatisfy { scalar in
            (48...57).contains(scalar.value) || (65...90).contains(scalar.value) || (97...122).contains(scalar.value)
        }
    }
}
