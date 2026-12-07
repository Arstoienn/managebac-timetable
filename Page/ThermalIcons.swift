import SwiftUI
#if os(iOS)
import CoreMotion
#endif

/* Glassmorphism's icons: small school things — a book, a flask, a bell, a
   mortarboard — finished as Wrapped finishes its objects. The shape is
   softened and its depth read off through the key's ramp, as After
   Effects' Colorama does, so it is coolest at its rim and hottest where it
   is thickest; then it is cut back to its own sharp outline, with the
   ramp's darkest colour left glowing round it. The hotter bands sit a
   little up and to the left, so each looks lit from there. */
enum ThermalIcons {
    /// The shapes, from SF Symbols, chosen to read at a small size.
    static let symbols = [
        "book.fill", "pencil", "flask.fill", "globe.asia.australia.fill", "music.note", "paintpalette.fill",
        "basketball.fill", "bell.fill", "backpack.fill", "graduationcap.fill", "lightbulb.fill", "crown.fill",
        "headphones", "paperplane.fill", "trophy.fill", "gamecontroller.fill", "star.fill", "heart.fill",
    ]

    private struct Kind: Hashable {
        let symbol: String
        let key: WrappedKey
        let size: CGFloat
        let scale: CGFloat
    }

    /* Each icon is drawn once, in each key and size it is wanted in, and
       kept: they fall all the time, and redrawing the softening every
       frame would be wasted. */
    @MainActor private static var drawn: [Kind: Image] = [:]

    @MainActor static func image(_ symbol: String, key: WrappedKey, size: CGFloat, scale: CGFloat) -> Image {
        let kind = Kind(symbol: symbol, key: key, size: size, scale: scale)
        if let image = drawn[kind] { return image }
        let renderer = ImageRenderer(content: ThermalIcon(symbol: symbol, key: key, size: size))
        renderer.scale = scale
        let image = renderer.cgImage.map { Image(decorative: $0, scale: scale) } ?? Image(systemName: symbol)
        drawn[kind] = image
        return image
    }
}

/// One icon, drawn live: `ThermalIcons.image` keeps a picture of it.
private struct ThermalIcon: View {
    let symbol: String
    let key: WrappedKey
    let size: CGFloat

    /// Where each of the ramp's colours after the first begins, by how solid the softened shape is.
    private static let bands: [Double] = [0.001, 0.5, 0.62, 0.72, 0.8, 0.87, 0.93]

    var body: some View {
        let ramp = key.ramp.map { Color(.sRGB, red: $0.x, green: $0.y, blue: $0.z) }
        let glyph = Image(systemName: symbol).font(.system(size: size * 0.7, weight: .heavy))
        ZStack {
            // the dark glow round it
            glyph.foregroundStyle(ramp[0]).blur(radius: size * 0.09)
            glyph.foregroundStyle(ramp[0]).blur(radius: size * 0.04)
            Canvas { context, canvas in
                guard let shape = context.resolveSymbol(id: 0) else { return }
                let middle = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
                for (band, color) in ramp.dropFirst().enumerated() {
                    var layer = context
                    layer.addFilter(.alphaThreshold(min: Self.bands[band], color: color))
                    layer.addFilter(.blur(radius: size * 0.055))
                    layer.drawLayer { layer in
                        layer.translateBy(x: -Double(band) * size * 0.007, y: -Double(band) * size * 0.011)
                        layer.draw(shape, at: middle)
                    }
                }
            } symbols: {
                // solid, so the softened shape's depth runs all the way to one
                glyph.foregroundStyle(.black).tag(0)
            }
            .mask(glyph)
        }
        .frame(width: size * 1.25, height: size * 1.25)
    }
}

/* The icons falling through the sky behind the boxes, like confetti: each
   from somewhere along the top at its own speed, gently swaying and
   tipping as it comes down, all of them faint, the nearer ones larger,
   brighter and faster.
   Once one has fallen out of sight it sets off again from the top,
   somewhere else and as another icon. On the iPhone they feel the phone
   move (SkyMotion): tip it and they drift well over to the low side, shake
   it and they are thrown against the shake and spring back,
   the near ones more than the far. With Reduce Motion they hang still. */
struct FallingIcons: View {
    let key: WrappedKey
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// How many are falling at once.
    private static let count = 24
    private static let size: CGFloat = 26
    /// How far above the top each starts, and below the bottom it goes, so it comes and goes out of sight.
    private static let margin: CGFloat = 40

    var body: some View {
        let images = ThermalIcons.symbols.map { ThermalIcons.image($0, key: key, size: Self.size, scale: displayScale) }
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let (lean, thrown) = Self.motion
            Canvas { context, size in
                let icons = images.map { context.resolve($0) }
                let travel = size.height + 2 * Self.margin
                for drop in 0..<Self.count {
                    // how near it is, 0 far to 1 near, and the rest of its own nature
                    let near = Self.random(drop, 0)
                    let speed = (20 + 60 * near) * (0.75 + 0.5 * Self.random(drop, 1))
                    let fallen = time * speed / travel + Self.random(drop, 2)
                    let lap = Int(fallen.rounded(.down))
                    let along = fallen - Double(lap)
                    // each time round, a new place along the top and a new icon
                    let x = Self.random(drop * 31 + lap, 3) * size.width
                        + sin(time * (0.5 + 0.7 * Self.random(drop, 4)) + Double(drop)) * 12
                    let y = -Self.margin + along * travel
                    let icon = Int(Self.random(drop * 17 + lap, 5) * Double(icons.count)) % icons.count
                    let tip = (Self.random(drop, 6) - 0.5) * 0.7 + sin(time * 0.9 + Double(drop) * 1.7) * 0.25
                    // how much this one feels the phone move: the near ones more, and each a little its own way
                    let feel = (0.5 + 0.8 * near) * (0.7 + 0.6 * Self.random(drop, 7))
                    var layer = context
                    // faint, so they stay in the sky and out of the way: a third at the nearest
                    layer.opacity = 0.3 * (0.6 + 0.4 * near)
                    layer.translateBy(x: x + (lean * 40 + thrown.dx) * feel, y: y + thrown.dy * feel)
                    layer.rotate(by: .radians(tip + thrown.dx * 0.012 * feel))
                    layer.scaleBy(x: 0.6 + 0.55 * near, y: 0.6 + 0.55 * near)
                    layer.draw(icons[icon], at: .zero)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        #if os(iOS)
        .onAppear { if !reduceMotion { SkyMotion.shared.start() } }
        .onDisappear { SkyMotion.shared.stop() }
        .onChange(of: reduceMotion) { _, still in
            if still { SkyMotion.shared.stop() } else { SkyMotion.shared.start() }
        }
        #endif
    }

    /// Which way the phone is tipped, and where a shake has thrown the icons; nothing on the Mac.
    @MainActor private static var motion: (lean: Double, thrown: CGVector) {
        #if os(iOS)
        (SkyMotion.shared.lean, SkyMotion.shared.thrown)
        #else
        (0, .zero)
        #endif
    }

    /// A number from 0 to 1 that looks random but is always the same for the same two numbers.
    private static func random(_ a: Int, _ b: Int) -> Double {
        let value = sin(Double(a) * 12.9898 + Double(b) * 78.233) * 43758.5453
        return value - value.rounded(.down)
    }
}

#if os(iOS)
/* The phone's motion, as the falling icons feel it. Which way it is tipped
   sideways, smoothed, so they drift a little to the low side; and a give
   that a shake sets going: each jolt of the phone pushes them the other
   way, as things in a jar lag behind it, and a spring brings them back,
   overshooting a little, within about a second. The hand's own small
   tremble is let through as nothing, so they only answer a real shake. It
   is read sixty times a second only while the icons are on screen. */
@MainActor
final class SkyMotion {
    static let shared = SkyMotion()

    /// -1 tipped fully to the left to 1 fully to the right.
    private(set) var lean: Double = 0
    /// Where a shake has thrown the icons, in points.
    private(set) var thrown = CGVector.zero
    private var velocity = CGVector.zero
    private let manager = CMMotionManager()
    private var watching = false

    private static let rate = 60.0
    /// Points a second squared for each g of the phone's jolt.
    private static let push = 4400.0
    private static let stiffness = 130.0
    private static let damping = 9.0
    /// The farthest the icons are thrown, so a hard shake doesn't fling them off the screen.
    private static let reach = 64.0

    func start() {
        guard !watching, manager.isDeviceMotionAvailable else { return }
        watching = true
        manager.deviceMotionUpdateInterval = 1 / Self.rate
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            let gravity = motion.gravity, jolt = motion.userAcceleration
            MainActor.assumeIsolated {
                self?.take(gravity: gravity, jolt: jolt)
            }
        }
    }

    func stop() {
        guard watching else { return }
        watching = false
        manager.stopDeviceMotionUpdates()
        lean = 0
        thrown = .zero
        velocity = .zero
    }

    private func take(gravity: CMAcceleration, jolt: CMAcceleration) {
        let step = 1 / Self.rate
        lean += (max(-1, min(1, gravity.x)) - lean) * 0.08
        // the phone's x is the screen's, its y the screen's upside down; the icons go against it
        let push = CGVector(dx: -Self.calm(jolt.x) * Self.push, dy: Self.calm(jolt.y) * Self.push)
        velocity.dx += (push.dx - Self.stiffness * thrown.dx - Self.damping * velocity.dx) * step
        velocity.dy += (push.dy - Self.stiffness * thrown.dy - Self.damping * velocity.dy) * step
        thrown.dx = max(-Self.reach, min(Self.reach, thrown.dx + velocity.dx * step))
        thrown.dy = max(-Self.reach, min(Self.reach, thrown.dy + velocity.dy * step))
    }

    /// A jolt in g, less the hand's tremble, which comes out as nothing.
    private static func calm(_ g: Double) -> Double {
        let tremble = 0.06
        return abs(g) < tremble ? 0 : g - (g > 0 ? tremble : -tremble)
    }
}
#endif
