import SwiftUI

/* Glassmorphism's colours and art, wherever they are drawn: the app's page
   (PageLook, WrappedField), and the widgets and the Live Activity, which
   take the look the app last picked (SharedLook). */

/// Wrapped's three key colours, and the ramp of light each one's art runs through.
enum WrappedKey: String, CaseIterable, Identifiable {
    case lilac, coral, lime

    var id: Self { self }
    static let key = "lookKey"

    var title: String { rawValue.capitalized }

    /// Every word and number on the page. 6.0, 6.3 and 13.6 to 1 on the ground.
    var color: Color { Color(rgb: keyRGB) }

    private var keyRGB: SIMD3<Double> {
        switch self {
        case .lilac: rgb(0x968EF1)
        case .coral: rgb(0xEB7D81)
        case .lime: rgb(0xC9F56C)
        }
    }

    /// The soft light Wrapped leaves in a page's corners when the art is elsewhere.
    var cornerGlow: Color {
        switch self {
        case .lilac: Color(rgb: rgb(0x2E2454))
        case .coral: Color(rgb: rgb(0x382124))
        case .lime: Color(rgb: rgb(0x303621))
        }
    }

    /* The art's eight colours, from the dark halo at its faint edge to the
       hottest core. The ramp never keeps to the key's own hue: lilac's art
       glows green and gold at its middle, coral's blue, lime's violet. */
    var ramp: [SIMD3<Double>] {
        switch self {
        case .lilac: [0x2B234B, 0x5138C7, 0x6A82DF, 0x6BA584, 0x568320, 0x6F9B41, 0xBDEFE8, 0xE3C976].map(rgb)
        case .coral: [0x4F262A, 0xA03936, 0xB76038, 0x849B3D, 0x3AD457, 0x2EAF9B, 0x4891EE, 0xA9FFFA].map(rgb)
        case .lime: [0x2C4423, 0x4E792A, 0x856A3D, 0xC34D5F, 0xA85597, 0x7E69F0, 0xA1BCF8, 0xB5E4FB].map(rgb)
        }
    }

    /* A point of the art, from how bright the light is there, 0 to 1: the
       ground where there is next to none, then up the ramp. As After
       Effects' Colorama does with a blurred shape, which is how Wrapped's
       art is made. */
    func fieldColor(_ intensity: Double) -> Color {
        let ramp = ramp
        let amount = min(1, max(0, (intensity - 0.03) / 0.15))
        let step = min(0.999, max(0, (intensity - 0.03) / 0.85)) * Double(ramp.count - 1)
        let below = Int(step), fraction = step - Double(below)
        let color = ramp[below] + (ramp[min(ramp.count - 1, below + 1)] - ramp[below]) * fraction
        return Color(rgb: Wrapped.groundRGB + (color - Wrapped.groundRGB) * amount)
    }

    /* One pool of the art as a radial gradient, reaching twice `spread` from
       its middle: the ramp read out along the radius, from the core to where
       it has faded into the ground. The light falls off softly and is a
       little rippled, on a scale of `scale` points, so the ramp's colours
       lie in bands; `time` moves the bands in towards the middle. */
    func pool(spread: Double, scale: Double, time: Double = 0) -> Gradient {
        let steps = 40
        let stops = (0...steps).map { step in
            let along = Double(step) / Double(steps)
            let r = along * spread * 2
            let light = exp(-pow(r / spread, 2)) * (0.86 + 0.14 * cos(r / scale * 15 - time * 1.16))
            return Gradient.Stop(color: fieldColor(light), location: along)
        }
        return Gradient(stops: stops)
    }
}

/// Wrapped's colours that are the same whatever the key.
enum Wrapped {
    static let groundRGB = rgb(0x1C1C1C)
    /// The page, behind everything.
    static let ground = Color(rgb: groundRGB)
    /// Words on a key-coloured or a white fill.
    static let onKey = Color(rgb: groundRGB)
    /// Behind a control with nothing else to it: the ground, a little see-through.
    static let scrim = Color(rgb: groundRGB).opacity(0.65)
    /// The second half of a line of chrome.
    static let whiteMuted = Color.white.opacity(0.62)
}

private func rgb(_ hex: UInt32) -> SIMD3<Double> {
    SIMD3(Double(hex >> 16 & 0xFF), Double(hex >> 8 & 0xFF), Double(hex & 0xFF)) / 255
}

private extension Color {
    init(rgb: SIMD3<Double>) {
        self.init(.sRGB, red: rgb.x, green: rgb.y, blue: rgb.z)
    }
}

extension Font {
    /// Glassmorphism's heavy face: names, numbers, the data in a sentence.
    static func heavy(_ style: Font.TextStyle) -> Font {
        .system(style, weight: .black).width(.expanded)
    }

    /// Its light face: the words round the data, and the boxes' titles.
    static func light(_ style: Font.TextStyle) -> Font {
        .system(style, weight: .regular).width(.expanded)
    }

    /// The heavy face at a size given outright, for the Live Activity, which sets every size.
    static func heavy(size: CGFloat) -> Font {
        .system(size: size, weight: .black).width(.expanded)
    }
}

/* Wrapped's grain: one to two device pixels of grey noise, laid over the
   art with an overlay blend so it shows most on the colour and hardly on
   the ground. Six tiles of it are made once; the page takes them in turn,
   twelve a second, and a widget, which can't move, takes the first. */
enum WrappedGrain {
    static let tiles: [CGImage] = (0..<6).compactMap { _ in noise(side: 256) }

    private static func noise(side: Int) -> CGImage? {
        let bytes = (0..<side * side).map { _ in UInt8(128 + Int.random(in: -45...45)) }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: side,
                       space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

// MARK: - Widgets and the Live Activity

/* The look the widgets and the Live Activity are drawn in. They can't see
   the app's own settings, so the app writes the look here, in the defaults
   it shares with them, each time it is picked: the key colour under
   Glassmorphism, or "pixel". */
enum SharedLook {
    private static let storeKey = "widgetLook"
    private static var defaults: UserDefaults { UserDefaults(suiteName: Profile.group) ?? .standard }

    /// Glassmorphism's key when that is the look; nil for Pixel.
    static var key: WrappedKey? {
        defaults.string(forKey: storeKey).flatMap(WrappedKey.init(rawValue:))
    }

    /// Records the look picked in the app, nil being Pixel; true when that is a change.
    @discardableResult
    static func save(_ key: WrappedKey?) -> Bool {
        let value = key?.rawValue ?? "pixel"
        guard defaults.string(forKey: storeKey) != value else { return false }
        defaults.set(value, forKey: storeKey)
        return true
    }
}

extension EnvironmentValues {
    /// Glassmorphism's key colour where a widget or the Live Activity is drawn in it; nil for Pixel.
    @Entry var wrappedKey: WrappedKey? = nil
}

extension Color {
    /// This colour in Pixel; under Glassmorphism, the key, which every word and number is in.
    func keyed(_ key: WrappedKey?) -> Color { key?.color ?? self }
}

/* Glassmorphism where nothing can move: behind a widget, and behind the
   Live Activity on the Lock Screen. The ground, and one pool of the art
   rising from the bottom right-hand corner, low, so the words keep to the
   dark; it is the page's bottom pool, held still. A widget has grain over
   it as the page does. The Live Activity has none: everything it draws is
   saved to a file with a limit on its size (see BlockPanel), and grain is
   a picture. */
struct WrappedCorner: View {
    let key: WrappedKey
    var grain = true

    var body: some View {
        GeometryReader { geo in
            let spread = 0.42 * min(geo.size.width, geo.size.height, 180)
            let center = CGPoint(x: geo.size.width + 0.1 * spread, y: geo.size.height + 0.35 * spread)
            ZStack {
                Wrapped.ground
                RadialGradient(gradient: key.pool(spread: spread, scale: spread * 2),
                               center: UnitPoint(x: center.x / max(1, geo.size.width), y: center.y / max(1, geo.size.height)),
                               startRadius: 0, endRadius: spread * 2)
                if grain, let tile = WrappedGrain.tiles.first {
                    Image(decorative: tile, scale: 2)
                        .resizable(resizingMode: .tile)
                        .blendMode(.overlay)
                        .opacity(0.4)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
