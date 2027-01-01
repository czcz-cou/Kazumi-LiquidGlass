import Foundation
import UIKit
import AVFoundation
import Flutter

#if canImport(NowPlaying)
import Observation
import NowPlaying
#endif

/// Bridges Flutter's media metadata and remote commands to iOS 27's NowPlaying
/// framework. Older iOS versions keep using AudioController -> audio_service
/// (MPNowPlayingInfoCenter / MPRemoteCommandCenter) on the Dart side.
///
/// Dart side: lib/services/player/now_playing_bridge.dart
@MainActor
final class KazumiNowPlayingBridge: NSObject {
    private let channel: FlutterMethodChannel
    private var modernController: AnyObject?
    private var audioSessionConfigured = false
    private var audioSessionFailureCount = 0
    private var nextAudioSessionRetryDate = Date.distantPast
    private var lastAudioSessionLogDate = Date.distantPast

    init(messenger: FlutterBinaryMessenger) {
        channel = FlutterMethodChannel(
            name: "com.predidit.kazumi/now_playing",
            binaryMessenger: messenger
        )
        super.init()
        channel.setMethodCallHandler { [weak self] call, result in
            Task { @MainActor [weak self] in
                guard let self else {
                    result(FlutterError(
                        code: "disposed",
                        message: "Now Playing bridge is unavailable",
                        details: nil
                    ))
                    return
                }
                self.handle(call, result: result)
            }
        }
        #if canImport(NowPlaying)
        if #available(iOS 27.0, *) {
            modernController = KazumiNowPlayingModernController {
                [weak self] action, value in
                Task { @MainActor [weak self] in
                    self?.sendCommand(action: action, value: value)
                }
            }
        }
        #endif
    }

    private var supportsMediaSession: Bool {
        #if canImport(NowPlaying)
        if #available(iOS 27.0, *), modernController != nil {
            return true
        }
        #endif
        return false
    }

    private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "getCapabilities":
            result(["mediaSession": supportsMediaSession])
        case "update":
            guard let arguments = call.arguments as? [String: Any],
                  let payload = KazumiNowPlayingPayload(dictionary: arguments) else {
                result(FlutterError(
                    code: "bad_args",
                    message: "update requires mediaId, title and numeric playback fields",
                    details: nil
                ))
                return
            }
            ensurePlaybackAudioSession()
            #if canImport(NowPlaying)
            if #available(iOS 27.0, *),
               let controller = modernController as? KazumiNowPlayingModernController {
                controller.update(payload)
            }
            #endif
            result(nil)
        case "clear":
            #if canImport(NowPlaying)
            if #available(iOS 27.0, *),
               let controller = modernController as? KazumiNowPlayingModernController {
                controller.clear()
            }
            #endif
            audioSessionConfigured = false
            audioSessionFailureCount = 0
            nextAudioSessionRetryDate = .distantPast
            result(nil)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    /// Keeps the app's AVAudioSession in a Now Playing-eligible state.
    ///
    /// Dart's audio_session already requests playback + active; this is the
    /// native safeguard for the video background audio path.
    ///
    /// media_kit's libmpv (its iOS "audiounit" audio output) configures the
    /// shared AVAudioSession too when audio output starts: it calls
    /// `setCategory:withOptions:` with `AVAudioSessionCategoryOptionMixWithOthers`
    /// (plus `AVAudioSessionModeMoviePlayback`). audiomxd records that as
    /// `InterruptionStyle = MixWithEveryone` and its NowPlayingAppManager then
    /// reports `allowedToBeNowPlayingApp NO` -> the audio I/O node is marked
    /// "not Now Playing eligible" -> mediaremoted treats this app as "not the
    /// now-playing client" and rejects every MediaSession activation request
    /// (`requestToBecomeApplicationPrimary` / `requestToBecomeSystemPrimary`).
    /// The result is that the system never shows the Lock Screen / Dynamic
    /// Island Now Playing UI. Re-assert a non-mixable `.playback` category
    /// whenever the options (or category / mode) get changed behind our back.
    /// Retries on failure use exponential backoff (2s -> 4s -> ... -> 30s cap)
    /// and logs are rate-limited to one line per 10s. Normal updates never enter
    /// backoff, so the mpv `MixWithOthers` category check above still runs on
    /// every player update when there is no failure.
    private func ensurePlaybackAudioSession() {
        let now = Date()
        guard now >= nextAudioSessionRetryDate else { return }
        let session = AVAudioSession.sharedInstance()
        do {
            if session.category != .playback
                || session.mode != .moviePlayback
                || !session.categoryOptions.isEmpty {
                try session.setCategory(.playback, mode: .moviePlayback, options: [])
            }
            if !audioSessionConfigured {
                try session.setActive(true)
                audioSessionConfigured = true
            }
            audioSessionFailureCount = 0
            nextAudioSessionRetryDate = .distantPast
        } catch {
            audioSessionFailureCount += 1
            let shift = min(audioSessionFailureCount - 1, 4)
            let delay = min(Double(1 << shift) * 2.0, 30.0)
            nextAudioSessionRetryDate = now.addingTimeInterval(delay)
            if now.timeIntervalSince(lastAudioSessionLogDate) >= 10 {
                lastAudioSessionLogDate = now
                NSLog(
                    "KazumiNowPlayingBridge: audio session setup failed (retry in %.0fs): %@",
                    delay,
                    error.localizedDescription
                )
            }
        }
    }

    private func sendCommand(action: String, value: Int) {
        var arguments: [String: Any] = ["action": action]
        switch action {
        case "seek":
            arguments["positionMs"] = value
        case "skipForward", "skipBackward":
            arguments["offsetSeconds"] = value
        default:
            break
        }
        channel.invokeMethod("command", arguments: arguments)
    }
}

private struct KazumiNowPlayingPayload {
    let mediaId: String
    let title: String
    let subtitle: String?
    let artworkPath: String?
    let durationSeconds: Double?
    let elapsedTime: Double
    let isPlaying: Bool
    let isLoading: Bool
    let isBuffering: Bool
    let isCompleted: Bool
    let speed: Float
    let skipSeconds: Int
    let canSkipNext: Bool
    let canSkipPrevious: Bool

    init?(dictionary: [String: Any]) {
        guard let mediaId = dictionary["mediaId"] as? String,
              !mediaId.isEmpty,
              let title = dictionary["title"] as? String,
              !title.isEmpty else {
            return nil
        }
        self.mediaId = mediaId
        self.title = title

        if let rawSubtitle = dictionary["subtitle"] as? String {
            let trimmed = rawSubtitle.trimmingCharacters(in: .whitespacesAndNewlines)
            self.subtitle = trimmed.isEmpty ? nil : trimmed
        } else {
            self.subtitle = nil
        }

        if let rawPath = dictionary["artworkPath"] as? String, !rawPath.isEmpty {
            self.artworkPath = rawPath
        } else {
            self.artworkPath = nil
        }

        let durationMs = Self.readDouble(dictionary["durationMs"])
        if let durationMs, durationMs > 0 {
            self.durationSeconds = durationMs / 1000.0
        } else {
            self.durationSeconds = nil
        }

        var elapsed = max(0, Self.readDouble(dictionary["positionMs"]) ?? 0) / 1000.0
        if let durationSeconds = self.durationSeconds {
            elapsed = min(elapsed, durationSeconds)
        }
        self.elapsedTime = elapsed

        self.isPlaying = Self.readBool(dictionary["playing"])
        self.isLoading = Self.readBool(dictionary["loading"])
        self.isBuffering = Self.readBool(dictionary["buffering"])
        self.isCompleted = Self.readBool(dictionary["completed"])

        let rawSpeed = Self.readDouble(dictionary["speed"]) ?? 1.0
        self.speed = Float(max(0.1, rawSpeed.isFinite ? rawSpeed : 1.0))

        let rawSkip = Self.readDouble(dictionary["skipSeconds"]) ?? 15.0
        self.skipSeconds = max(1, min(600, Int(rawSkip.rounded())))

        self.canSkipNext = Self.readBool(dictionary["canSkipToNext"])
        self.canSkipPrevious = Self.readBool(dictionary["canSkipToPrevious"])
    }

    private static func readDouble(_ value: Any?) -> Double? {
        if let number = value as? NSNumber {
            let doubleValue = number.doubleValue
            return doubleValue.isFinite ? doubleValue : nil
        }
        if let string = value as? String, let doubleValue = Double(string) {
            return doubleValue.isFinite ? doubleValue : nil
        }
        return nil
    }

    private static func readBool(_ value: Any?) -> Bool {
        if let boolValue = value as? Bool {
            return boolValue
        }
        if let number = value as? NSNumber {
            return number.boolValue
        }
        return false
    }
}

#if canImport(NowPlaying)
@available(iOS 27.0, *)
@Observable
@MainActor
private final class KazumiNowPlayingModel: MediaSessionRepresentable {
    let id: String = "kazumi-now-playing"

    var mediaId: String = ""
    var title: String = ""
    var subtitle: String?
    var durationSeconds: Double?
    var artworkPath: String?
    var artwork: Artwork?
    var isPlaying: Bool = false
    var isLoading: Bool = false
    var isBuffering: Bool = false
    var isCompleted: Bool = false
    var speed: Float = 1.0
    var elapsedTime: Double = 0
    var timestamp: Date = Date()
    var canSkipNext: Bool = false
    var canSkipPrevious: Bool = false
    var skipSeconds: Int = 15

    @ObservationIgnored
    private let sendCommand: (String, Int) -> Void

    init(sendCommand: @escaping (String, Int) -> Void) {
        self.sendCommand = sendCommand
    }

    var content: (any MediaContentRepresentable)? {
        guard !mediaId.isEmpty, !title.isEmpty else {
            return nil
        }
        let duration: MediaDuration? = durationSeconds.map { .finite($0) }
        return GenericContent(
            id: mediaId,
            title: title,
            subtitle: subtitle,
            type: .video,
            duration: duration,
            artwork: artwork
        )
    }

    var playbackSnapshot: MediaPlaybackSnapshot? {
        guard !mediaId.isEmpty else {
            return nil
        }
        // media_kit keeps `playing` true while buffering/loading, so the
        // loading/buffering check must run before `isPlaying` to be reachable.
        let state: MediaPlaybackSnapshot.PlaybackState
        if isCompleted {
            state = .stopped
        } else if isLoading || isBuffering {
            state = .buffering
        } else if isPlaying {
            state = .playing(rate: speed)
        } else {
            state = .paused
        }
        return MediaPlaybackSnapshot(
            state: state,
            defaultPlaybackRate: speed,
            elapsedTime: elapsedTime,
            timestamp: timestamp
        )
    }

    var commands: [MediaCommand] {
        let interval = TimeInterval(skipSeconds)
        return [
            .play { [weak self] in
                guard let self else { return }
                self.sendCommand("play", 0)
            },
            .pause { [weak self] in
                guard let self else { return }
                self.sendCommand("pause", 0)
            },
            .togglePlayPause { [weak self] in
                guard let self else { return }
                self.sendCommand("toggle", 0)
            },
            .seekToPosition { [weak self] time in
                guard let self else { return }
                let milliseconds = Int((max(0, time) * 1000.0).rounded())
                self.sendCommand("seek", milliseconds)
            },
            .skipForward(preferredIntervals: [interval]) { [weak self] systemInterval in
                guard let self else { return }
                let seconds = Self.resolveSkipSeconds(
                    systemInterval,
                    fallback: self.skipSeconds
                )
                self.sendCommand("skipForward", seconds)
            },
            .skipBackward(preferredIntervals: [interval]) { [weak self] systemInterval in
                guard let self else { return }
                let seconds = Self.resolveSkipSeconds(
                    systemInterval,
                    fallback: self.skipSeconds
                )
                self.sendCommand("skipBackward", seconds)
            },
            .next { [weak self] in
                guard let self else { return }
                self.sendCommand("nextEpisode", 0)
            }.enabled(canSkipNext),
            .previous { [weak self] in
                guard let self else { return }
                self.sendCommand("previousEpisode", 0)
            }.enabled(canSkipPrevious),
        ]
    }

    func apply(_ payload: KazumiNowPlayingPayload) {
        let metadataChanged =
            mediaId != payload.mediaId ||
            title != payload.title ||
            subtitle != payload.subtitle ||
            durationSeconds != payload.durationSeconds ||
            artworkPath != payload.artworkPath
        // Refresh the snapshot time anchor only when playback state/rate or
        // position changed; stationary paused updates leave timestamp alone.
        let timingChanged =
            isPlaying != payload.isPlaying ||
            isLoading != payload.isLoading ||
            isBuffering != payload.isBuffering ||
            isCompleted != payload.isCompleted ||
            speed != payload.speed ||
            elapsedTime != payload.elapsedTime

        // Observation notifies on every write, so only assign changed fields.
        if mediaId != payload.mediaId { mediaId = payload.mediaId }
        if title != payload.title { title = payload.title }
        if subtitle != payload.subtitle { subtitle = payload.subtitle }
        if durationSeconds != payload.durationSeconds {
            durationSeconds = payload.durationSeconds
        }
        if metadataChanged || artwork == nil {
            if artworkPath != payload.artworkPath {
                artworkPath = payload.artworkPath
            }
            artwork = Self.makeArtwork(
                mediaId: payload.mediaId,
                path: payload.artworkPath
            )
        }
        if isPlaying != payload.isPlaying { isPlaying = payload.isPlaying }
        if isLoading != payload.isLoading { isLoading = payload.isLoading }
        if isBuffering != payload.isBuffering { isBuffering = payload.isBuffering }
        if isCompleted != payload.isCompleted {
            isCompleted = payload.isCompleted
        }
        if speed != payload.speed { speed = payload.speed }
        if elapsedTime != payload.elapsedTime {
            elapsedTime = payload.elapsedTime
        }
        if timingChanged {
            timestamp = Date()
        }
        if canSkipNext != payload.canSkipNext {
            canSkipNext = payload.canSkipNext
        }
        if canSkipPrevious != payload.canSkipPrevious {
            canSkipPrevious = payload.canSkipPrevious
        }
        if skipSeconds != payload.skipSeconds {
            skipSeconds = payload.skipSeconds
        }
    }

    func reset() {
        mediaId = ""
        title = ""
        subtitle = nil
        durationSeconds = nil
        artworkPath = nil
        artwork = nil
        isPlaying = false
        isLoading = false
        isBuffering = false
        isCompleted = false
        speed = 1.0
        elapsedTime = 0
        timestamp = Date()
        canSkipNext = false
        canSkipPrevious = false
        skipSeconds = 15
    }

    private static func makeArtwork(mediaId: String, path: String?) -> Artwork? {
        guard let path, !path.isEmpty,
              FileManager.default.fileExists(atPath: path) else {
            return nil
        }
        let url = URL(fileURLWithPath: path)
        let artworkId = "\(mediaId)|\(path)"
        return Artwork(id: artworkId) { _ in
            // Move blocking disk IO off the caller's executor so large cover
            // files never stall a Swift concurrency cooperative-pool thread.
            let data = try await Task.detached(priority: .userInitiated) {
                try Data(contentsOf: url)
            }.value
            return try ArtworkRepresentation(data: data)
        }
    }

    private static func resolveSkipSeconds(
        _ value: TimeInterval,
        fallback: Int
    ) -> Int {
        guard value.isFinite, value > 0, value < 3600 else { return fallback }
        return Int(value.rounded())
    }
}

@available(iOS 27.0, *)
@MainActor
private final class KazumiNowPlayingModernController {
    private static let maxSystemPrimaryAttempts = 3
    private static let activationLogInterval: TimeInterval = 10

    private let model: KazumiNowPlayingModel
    private var session: MediaSession<KazumiNowPlayingModel>?
    private var applicationPrimary = false
    private var systemPrimary = false
    private var activationTask: Task<Void, Never>?
    private var activationGeneration = 0
    private var lastActivationLogDate = Date.distantPast

    init(sendCommand: @escaping (String, Int) -> Void) {
        self.model = KazumiNowPlayingModel(sendCommand: sendCommand)
    }

    func update(_ payload: KazumiNowPlayingPayload) {
        model.apply(payload)
        if session == nil {
            session = MediaSession(model)
            applicationPrimary = false
            systemPrimary = false
        }
        requestActivationIfNeeded()
    }

    private func requestActivationIfNeeded() {
        guard let session else { return }
        if session.isApplicationPrimary { applicationPrimary = true }
        if session.isSystemPrimary { systemPrimary = true }
        guard !(applicationPrimary && systemPrimary), activationTask == nil else {
            return
        }
        // Apple requires the app to be foreground for system-primary requests;
        // don't spawn a task or consume system-primary retries while backgrounded.
        if applicationPrimary && UIApplication.shared.applicationState != .active {
            return
        }
        let generation = activationGeneration
        activationTask = Task { @MainActor [weak self] in
            defer {
                if let self, self.activationGeneration == generation {
                    self.activationTask = nil
                }
            }
            var applicationBackoff: TimeInterval = 2
            var systemPrimaryAttempts = 0
            var systemPrimaryBackoff: TimeInterval = 1

            while !Task.isCancelled {
                guard let self,
                      self.activationGeneration == generation,
                      let session = self.session else {
                    return
                }

                if !self.applicationPrimary || !session.isApplicationPrimary {
                    do {
                        try await session.requestToBecomeApplicationPrimary()
                        guard self.activationGeneration == generation,
                              !Task.isCancelled else { return }
                        self.applicationPrimary = true
                        applicationBackoff = 2
                    } catch is CancellationError {
                        return
                    } catch {
                        guard self.activationGeneration == generation,
                              !Task.isCancelled else { return }
                        self.logActivationIssueThrottled(
                            "applicationPrimary failed (retry in \(Int(applicationBackoff))s): \(error.localizedDescription)"
                        )
                        do {
                            try await Task.sleep(nanoseconds: UInt64(applicationBackoff * 1_000_000_000))
                        } catch {
                            return
                        }
                        applicationBackoff = min(applicationBackoff * 2, 30)
                        continue
                    }
                } else {
                    self.applicationPrimary = true
                }

                if session.isSystemPrimary {
                    self.systemPrimary = true
                    return
                }
                if self.systemPrimary
                    || systemPrimaryAttempts >= Self.maxSystemPrimaryAttempts {
                    self.systemPrimary = true
                    return
                }
                guard UIApplication.shared.applicationState == .active else {
                    // Application-primary is already active; retry system-primary
                    // from a later foreground update without burning attempts.
                    return
                }

                systemPrimaryAttempts += 1
                do {
                    try await session.requestToBecomeSystemPrimary()
                } catch is CancellationError {
                    return
                } catch {
                    self.logActivationIssueThrottled(
                        "systemPrimary failed (attempt \(systemPrimaryAttempts)/\(Self.maxSystemPrimaryAttempts)): \(error.localizedDescription)"
                    )
                }
                guard self.activationGeneration == generation,
                      !Task.isCancelled else { return }

                if session.isSystemPrimary
                    || systemPrimaryAttempts >= Self.maxSystemPrimaryAttempts {
                    self.systemPrimary = true
                    if !session.isSystemPrimary {
                        self.logActivationIssueThrottled(
                            "systemPrimary stopped retrying after \(systemPrimaryAttempts) attempts; keeping application-primary"
                        )
                    }
                    return
                }

                do {
                    try await Task.sleep(nanoseconds: UInt64(systemPrimaryBackoff * 1_000_000_000))
                } catch {
                    return
                }
                systemPrimaryBackoff = min(systemPrimaryBackoff * 2, 4)
            }
        }
    }

    private func logActivationIssueThrottled(_ message: @autoclosure () -> String) {
        let now = Date()
        guard now.timeIntervalSince(lastActivationLogDate)
            >= Self.activationLogInterval else { return }
        lastActivationLogDate = now
        NSLog("KazumiNowPlayingBridge: MediaSession %@", message())
    }

    func clear() {
        activationGeneration += 1
        activationTask?.cancel()
        activationTask = nil
        applicationPrimary = false
        systemPrimary = false
        // Releasing the session removes it from the system's Now Playing UI.
        session = nil
        model.reset()
    }
}
#endif
