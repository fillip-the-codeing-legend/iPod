import AVFoundation
import Combine
import Foundation

@MainActor
final class MusicPlaybackController: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var currentTrack: MusicTrack?
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var duration: TimeInterval = 0

    private var player: AVAudioPlayer?
    private var progressTimer: Timer?
    private var scopedURL: URL?
    private var queue: [MusicTrack] = []
    private var queueIndex = 0

    func play(_ track: MusicTrack, from library: MusicLibrary, queue newQueue: [MusicTrack]? = nil) throws {
        stop(releaseAccess: true)
        if let newQueue, !newQueue.isEmpty {
            queue = newQueue
            queueIndex = newQueue.firstIndex(of: track) ?? 0
        } else if queue.isEmpty || !queue.contains(track) {
            queue = [track]
            queueIndex = 0
        } else {
            queueIndex = queue.firstIndex(of: track) ?? 0
        }
        let resolved = try library.url(for: track)
        if resolved.needsSecurityScope {
            guard resolved.url.startAccessingSecurityScopedResource() else {
                throw NSError(domain: "MusicPlayback", code: 1, userInfo: [NSLocalizedDescriptionKey: "Får ikke tilgang til originalfilen. Velg filen på nytt eller kopier den til appen."])
            }
            scopedURL = resolved.url
        }

        do {
            let newPlayer = try AVAudioPlayer(contentsOf: resolved.url)
            newPlayer.delegate = self
            guard newPlayer.prepareToPlay(), newPlayer.play() else {
                throw NSError(domain: "MusicPlayback", code: 2, userInfo: [NSLocalizedDescriptionKey: "Denne lydfilen kunne ikke spilles av."])
            }
            player = newPlayer
            currentTrack = track
            currentTime = 0
            duration = newPlayer.duration
            isPlaying = true
            startProgressTimer()
        } catch {
            releaseScopedAccess()
            throw error
        }
    }

    func skip(by offset: Int, from library: MusicLibrary) throws {
        guard !queue.isEmpty else { return }
        queueIndex = (queueIndex + offset + queue.count) % queue.count
        try play(queue[queueIndex], from: library, queue: queue)
    }

    func togglePlayback() {
        guard let player else { return }
        if player.isPlaying {
            player.pause()
            isPlaying = false
            progressTimer?.invalidate()
            progressTimer = nil
        } else if player.play() {
            isPlaying = true
            startProgressTimer()
        }
    }

    func seek(to value: Double) {
        guard let player else { return }
        player.currentTime = min(max(value, 0), player.duration)
        currentTime = player.currentTime
    }

    func stop(releaseAccess: Bool = true) {
        player?.stop()
        player = nil
        progressTimer?.invalidate()
        progressTimer = nil
        isPlaying = false
        currentTime = 0
        duration = 0
        currentTrack = nil
        if releaseAccess { releaseScopedAccess() }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        stop()
    }

    private func startProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let player = self.player else { return }
                self.currentTime = player.currentTime
            }
        }
    }

    private func releaseScopedAccess() {
        if let scopedURL { scopedURL.stopAccessingSecurityScopedResource() }
        scopedURL = nil
    }
}
