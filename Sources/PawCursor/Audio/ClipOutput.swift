import Foundation
import AVFoundation

/// Native macOS audio output for short PCM16 WAV clips (replaces Win32 WASAPI `ClipOutput.cs`).
/// Uses `AVAudioPlayer(data:)` for zero-latency in-memory playback of both 22050Hz and 24000Hz mono
/// PCM16 WAV buffers, supporting instant stop/replace and releasing hardware resources when idle.
/// Thread-safe: all player state is synchronized via `NSLock`, and callers drive playback off the UI thread.
final class ClipOutput {
    private let lock = NSLock()
    private var currentPlayer: AVAudioPlayer?
    private var disposed = false

    init() {}

    deinit {
        dispose()
    }

    /// Plays an in-memory PCM16 WAV clip, immediately stopping any previous clip.
    func play(_ wavData: Data) {
        lock.lock()
        defer { lock.unlock() }
        if disposed || wavData.isEmpty { return }

        stopLocked()

        do {
            let player = try AVAudioPlayer(data: wavData, fileTypeHint: AVFileType.wav.rawValue)
            player.volume = 1.0
            player.numberOfLoops = 0
            player.prepareToPlay()
            if player.play() {
                currentPlayer = player
            }
        } catch {
            // Gracefully ignore playback failure on headless / audio-less environments.
            currentPlayer = nil
        }
    }

    /// Convenience overload accepting a byte array (`[UInt8]`).
    func play(_ pcm: [UInt8]) {
        play(Data(pcm))
    }

    /// Immediately stops active playback and releases the player.
    func stop() {
        lock.lock()
        defer { lock.unlock() }
        stopLocked()
    }

    /// Releases any held audio session / player resources after an idle period.
    func idle() {
        stop()
    }

    /// Disposes this output permanently.
    func dispose() {
        lock.lock()
        defer { lock.unlock() }
        if disposed { return }
        disposed = true
        stopLocked()
    }

    private func stopLocked() {
        if let player = currentPlayer {
            if player.isPlaying {
                player.stop()
            }
            currentPlayer = nil
        }
    }
}
