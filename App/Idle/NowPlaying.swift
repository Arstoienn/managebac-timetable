import MediaPlayer
import SwiftUI

/* What the Music app is playing, and its buttons. It is the system's own
   player, so it needs no Apple Music developer account: only permission,
   asked once, to see what is playing. Other apps' music (Spotify and the like) isn't
   shown to apps, so this is the Music app's alone. The cover is shrunk to
   twenty-four pixels a side and stippled into the room's colours, so it
   is pixel art like everything round it. */
@MainActor @Observable
final class NowPlaying {
    static let shared = NowPlaying()

    private(set) var title: String?
    private(set) var artist: String?
    private(set) var isPlaying = false
    private(set) var cover: CGImage?
    /// The cover at twice the size, for the page of its own.
    private(set) var coverLarge: CGImage?
    private(set) var allowed = MPMediaLibrary.authorizationStatus() == .authorized
    private(set) var askedBefore = MPMediaLibrary.authorizationStatus() != .notDetermined

    private let player = MPMusicPlayerController.systemMusicPlayer
    private var listening = false
    private var coverOf: MPMediaEntityPersistentID?

    func start() {
        if IdleMode.testing.contains("music") {
            title = "Midnight Static"
            artist = "Test Pattern"
            isPlaying = true
            cover = Self.pixelated(Self.testCover())
            coverLarge = Self.pixelated(Self.testCover(), size: 48)
            return
        }
        allowed = MPMediaLibrary.authorizationStatus() == .authorized
        guard allowed else { return }
        if !listening {
            listening = true
            player.beginGeneratingPlaybackNotifications()
            for name in [Notification.Name.MPMusicPlayerControllerNowPlayingItemDidChange,
                         .MPMusicPlayerControllerPlaybackStateDidChange] {
                NotificationCenter.default.addObserver(forName: name, object: player, queue: .main) { _ in
                    MainActor.assumeIsolated { NowPlaying.shared.read() }
                }
            }
        }
        read()
    }

    func ask() async {
        _ = await withCheckedContinuation { (done: CheckedContinuation<MPMediaLibraryAuthorizationStatus, Never>) in
            MPMediaLibrary.requestAuthorization { done.resume(returning: $0) }
        }
        askedBefore = true
        start()
    }

    /// Look again: the player's own notices are known to go missing.
    func read() {
        guard allowed, !IdleMode.testing.contains("music") else { return }
        let item = player.nowPlayingItem
        title = item?.title
        artist = item?.artist
        isPlaying = player.playbackState == .playing
        if item?.persistentID != coverOf {
            coverOf = item?.persistentID
            let art = item?.artwork?.image(at: CGSize(width: 192, height: 192))?.cgImage
            cover = Self.pixelated(art)
            coverLarge = Self.pixelated(art, size: 48)
        }
    }

    func playPause() {
        if IdleMode.testing.contains("music") { isPlaying.toggle(); return }
        isPlaying ? player.pause() : player.play()
        isPlaying.toggle()
    }

    func next() { player.skipToNextItem() }

    /// How far into the song, and how long it is, in seconds.
    var elapsed: TimeInterval {
        if IdleMode.testing.contains("music") { return Date.now.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 214) }
        let t = player.currentPlaybackTime
        return t.isFinite ? max(0, t) : 0
    }

    var duration: TimeInterval {
        if IdleMode.testing.contains("music") { return 214 }
        return player.nowPlayingItem?.playbackDuration ?? 0
    }
    func previous() { player.skipToPreviousItem() }

    // MARK: The cover in pixels

    static let coverSize = 24

    /// The cover at 24 by 24, every colour drawn a little towards the room's
    /// purples and stippled down to a few levels.
    static func pixelated(_ source: CGImage?, size n: Int = 24) -> CGImage? {
        guard let source else { return nil }
        var bytes = [UInt8](repeating: 0, count: n * n * 4)
        bytes.withUnsafeMutableBytes { raw in
            guard let context = CGContext(data: raw.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return }
            context.interpolationQuality = .high
            context.draw(source, in: CGRect(x: 0, y: 0, width: n, height: n))
        }
        let tint = Pixel(0x6B3CC8)
        for y in 0..<n { for x in 0..<n {
            let i = (y * n + x) * 4
            var p = Pixel(r: bytes[i], g: bytes[i + 1], b: bytes[i + 2]).mixed(tint, 0.18)
            func level(_ v: UInt8) -> UInt8 {
                let steps = 4.0
                let f = Double(v) / 255 * steps
                let up = f - f.rounded(.down) > Dither.threshold(x, y) ? 1.0 : 0.0
                return UInt8(min(255, (f.rounded(.down) + up) / steps * 255))
            }
            p = Pixel(r: level(p.r), g: level(p.g), b: level(p.b))
            bytes[i] = p.r; bytes[i + 1] = p.g; bytes[i + 2] = p.b; bytes[i + 3] = 255
        } }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    /// A sunset of a cover, for trying the card out with nothing playing.
    private static func testCover() -> CGImage? {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 96, height: 96))
        return renderer.image { context in
            let colors = [UIColor(red: 1, green: 0.4, blue: 0.75, alpha: 1).cgColor, UIColor(red: 0.2, green: 0.1, blue: 0.5, alpha: 1).cgColor]
            let gradient = CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: [0, 1])!
            context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: 96), options: [])
            UIColor(red: 1, green: 0.9, blue: 0.5, alpha: 1).setFill()
            context.cgContext.fillEllipse(in: CGRect(x: 30, y: 40, width: 36, height: 36))
        }.cgImage
    }
}
