import Combine
import Foundation
import SpotifyiOS
import SwiftUI
import UIKit

@MainActor
final class SpotifyPlaybackController: NSObject, ObservableObject {
    @Published private(set) var isConnected = false
    @Published private(set) var trackTitle: String?
    @Published private(set) var artistName: String?
    @Published private(set) var albumName: String?
    @Published private(set) var artwork: UIImage?
    @Published private(set) var isPaused = true
    @Published private(set) var playbackPosition: Double = 0
    @Published private(set) var trackDuration: Double = 0
    @Published private(set) var trackURI: String?
    @Published private(set) var contextURI: String?
    @Published private(set) var contextTitle: String?
    @Published private(set) var statusMessage = "Spotify kobles til når du velger en lagret lenke."

    private let redirectURL = URL(string: "no.ipod.music://spotify-callback")!
    private var accessToken: String?
    private var progressTimer: Timer?
    private var isConnecting = false

    private var clientID: String {
        Bundle.main.object(forInfoDictionaryKey: "SpotifyClientID") as? String ?? ""
    }

    private lazy var appRemote: SPTAppRemote = {
        let configuration = SPTConfiguration(clientID: clientID, redirectURL: redirectURL)
        let remote = SPTAppRemote(configuration: configuration, logLevel: .error)
        remote.delegate = self
        return remote
    }()

    func play(_ link: SpotifyLink) {
        guard !clientID.isEmpty, clientID != "SET_SPOTIFY_CLIENT_ID" else {
            statusMessage = "Legg inn Spotify-klient-ID i Info.plist før du kobler til."
            return
        }

        if appRemote.isConnected {
            appRemote.playerAPI?.play(link.uri) { [weak self] _, error in
                if let error { self?.statusMessage = error.localizedDescription }
            }
            return
        }

        statusMessage = "Åpner Spotify …"
        appRemote.authorizeAndPlayURI(link.uri) { [weak self] installed in
            guard let self else { return }
            if !installed {
                self.statusMessage = "Installer Spotify-appen for å spille av lenken."
            }
        }
    }

    func handleCallback(_ url: URL) {
        guard url.scheme == redirectURL.scheme else { return }
        let parameters = appRemote.authorizationParameters(from: url)
        if let token = parameters?[SPTAppRemoteAccessTokenKey] as? String {
            accessToken = token
            appRemote.connectionParameters.accessToken = token
            isConnecting = true
            appRemote.connect()
        } else if let error = parameters?[SPTAppRemoteErrorDescriptionKey] as? String {
            statusMessage = "Spotify-innlogging mislyktes: \(error)"
        }
    }

    func sceneChanged(_ phase: ScenePhase) {
        switch phase {
        case .active:
            if accessToken != nil, !appRemote.isConnected, !isConnecting {
                isConnecting = true
                appRemote.connect()
            }
        case .inactive, .background:
            if appRemote.isConnected { appRemote.disconnect() }
        @unknown default:
            break
        }
    }

    func togglePlayback() {
        guard isConnected else { return }
        if isPaused {
            appRemote.playerAPI?.resume(nil)
        } else {
            appRemote.playerAPI?.pause(nil)
        }
    }

    func stopPlayback() {
        if isConnected {
            appRemote.playerAPI?.pause(nil)
            appRemote.disconnect()
        }
        isConnected = false
        trackTitle = nil
        artistName = nil
        albumName = nil
        artwork = nil
        trackURI = nil
        contextURI = nil
        contextTitle = nil
        isPaused = true
        playbackPosition = 0
        trackDuration = 0
        progressTimer?.invalidate()
        statusMessage = "Spotify er koblet fra iPod-spilleren."
    }

    func skip(by offset: Int) {
        guard isConnected else { return }
        if offset < 0 {
            appRemote.playerAPI?.skip(toPrevious: nil)
        } else {
            appRemote.playerAPI?.skip(toNext: nil)
        }
    }

    func seek(to seconds: Double) {
        guard isConnected else { return }
        let position = max(0, Int(seconds * 1_000))
        appRemote.playerAPI?.seek(toPosition: position, callback: nil)
        playbackPosition = Double(position) / 1_000
    }

    private func startProgressTimer() {
        progressTimer?.invalidate()
        guard !isPaused else { return }
        progressTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.isPaused else { return }
                self.playbackPosition = min(self.playbackPosition + 1, self.trackDuration)
            }
        }
    }
}

extension SpotifyPlaybackController: SPTAppRemoteDelegate {
    func appRemoteDidEstablishConnection(_ appRemote: SPTAppRemote) {
        isConnecting = false
        isConnected = true
        statusMessage = "Koblet til Spotify"
        appRemote.playerAPI?.delegate = self
        appRemote.playerAPI?.subscribe(toPlayerState: { [weak self] _, error in
            if let error { self?.statusMessage = error.localizedDescription }
        })
        appRemote.playerAPI?.getPlayerState { [weak self] state, _ in
            guard let state = state as? SPTAppRemotePlayerState else { return }
            self?.playerStateDidChange(state)
        }
    }

    func appRemote(_ appRemote: SPTAppRemote, didFailConnectionAttemptWithError error: Error?) {
        isConnecting = false
        isConnected = false
        statusMessage = error?.localizedDescription ?? "Kunne ikke koble til Spotify."
    }

    func appRemote(_ appRemote: SPTAppRemote, didDisconnectWithError error: Error?) {
        isConnecting = false
        isConnected = false
        progressTimer?.invalidate()
        if let error { statusMessage = error.localizedDescription }
    }
}

extension SpotifyPlaybackController: SPTAppRemotePlayerStateDelegate {
    func playerStateDidChange(_ playerState: SPTAppRemotePlayerState) {
        let track = playerState.track
        trackTitle = track.name
        artistName = track.artist.name
        albumName = track.album.name
        trackURI = track.uri
        contextURI = playerState.contextURI.absoluteString
        contextTitle = playerState.contextTitle
        isPaused = playerState.isPaused
        playbackPosition = Double(playerState.playbackPosition) / 1_000
        trackDuration = Double(track.duration) / 1_000
        statusMessage = isPaused ? "Spotify er satt på pause" : "Spiller fra Spotify"
        startProgressTimer()

        appRemote.imageAPI?.fetchImage(forItem: track, with: CGSize(width: 640, height: 640)) { [weak self] image, _ in
            guard let image = image as? UIImage else { return }
            self?.artwork = image
        }
    }
}
