import CoreGraphics
import CoreText
import Foundation

/* The idle screen's frame, painted a pixel at a time as the sky is
   (Common/PixelSky.swift), and its pixel font. Whole pixels only: nothing
   in the room drifts by half a pixel the way the sky's clouds do. */
struct RoomCanvas {
    let width: Int
    let height: Int
    var pixels: [Pixel]

    init(width: Int, height: Int, fill: Pixel = Pixel(0)) {
        self.width = width
        self.height = height
        pixels = Array(repeating: fill, count: width * height)
    }

    @inline(__always) func contains(_ x: Int, _ y: Int) -> Bool {
        x >= 0 && y >= 0 && x < width && y < height
    }

    subscript(x: Int, y: Int) -> Pixel {
        get { contains(x, y) ? pixels[y * width + x] : Pixel(0) }
        set { if contains(x, y) { pixels[y * width + x] = newValue } }
    }

    mutating func fill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: Pixel) {
        let x0 = max(0, x), y0 = max(0, y), x1 = min(width, x + w), y1 = min(height, y + h)
        guard x0 < x1, y0 < y1 else { return }
        for yy in y0..<y1 {
            let row = yy * width
            for xx in x0..<x1 { pixels[row + xx] = color }
        }
    }

    mutating func fill(_ rect: IRect, _ color: Pixel) {
        fill(rect.x, rect.y, rect.w, rect.h, color)
    }

    /// Lay a colour over what is there, part way.
    mutating func blend(_ x: Int, _ y: Int, _ color: Pixel, _ amount: Double) {
        guard contains(x, y), amount > 0 else { return }
        let i = y * width + x
        pixels[i] = amount >= 1 ? color : pixels[i].mixed(color, amount)
    }

    /// A sprite with its top left at `x`, `y`; its empty cells leave the room showing.
    mutating func draw(_ sprite: Sprite, x: Int, y: Int) {
        for sy in 0..<sprite.height {
            for sx in 0..<sprite.width {
                if let color = sprite.cells[sy * sprite.width + sx] { self[x + sx, y + sy] = color }
            }
        }
    }

    var image: CGImage? {
        let data = pixels.withUnsafeBytes { Data($0) }
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

/// A rectangle in whole pixels.
struct IRect: Equatable {
    var x: Int
    var y: Int
    var w: Int
    var h: Int

    var maxX: Int { x + w }
    var maxY: Int { y + h }
    var midX: Int { x + w / 2 }
    var midY: Int { y + h / 2 }

    func contains(_ px: Int, _ py: Int) -> Bool { px >= x && px < maxX && py >= y && py < maxY }
}

/// Ordered dither, as the sky's: stippling one flat colour into the next
/// keeps the room to a few colours, the way pixel art is drawn by hand.
enum Dither {
    private static let tile: [Double] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map { ($0 + 0.5) / 16 }

    @inline(__always) static func threshold(_ x: Int, _ y: Int) -> Double {
        tile[(y & 3) * 4 + (x & 3)]
    }

    /// `a` or `b`, stippled by how far `t` is from one to the other.
    @inline(__always) static func pick(_ a: Pixel, _ b: Pixel, _ t: Double, _ x: Int, _ y: Int) -> Pixel {
        t > threshold(x, y) ? b : a
    }

    /// Along a ramp of colours, `t` from 0 to 1, stippled between neighbours.
    static func ramp(_ colors: [Pixel], _ t: Double, _ x: Int, _ y: Int) -> Pixel {
        let s = max(0, min(1, t)) * Double(colors.count - 1)
        let i = min(colors.count - 2, Int(s))
        return pick(colors[i], colors[i + 1], s - Double(i), x, y)
    }
}

/// The same number from 0 up to 1 every time for the same seed: what puts
/// each book on the shelf and each line on the monitor where it was.
func roomNoise(_ seed: Int) -> Double {
    var x = UInt64(truncatingIfNeeded: seed) &* 0x9E37_79B9_7F4A_7C15
    x ^= x >> 31
    x &*= 0xBF58_476D_1CE4_E5B9
    x ^= x >> 29
    return Double(x >> 11) / Double(1 << 53)
}

// MARK: - The font

/* Letters drawn by hand on a five by seven grid, as on an old computer's
   screen, two rows above for room and two below for the tails of g, j, p,
   q and y. Anything not drawn here — Chinese above all, as a reminder may
   well be in it — is the system's own font, drawn small with its edges left
   hard so it sits among the rest as pixels too. */
@MainActor
enum PixelFont {
    /// Rows in a line of text.
    static let lineHeight = 12
    /// The row the capitals start on.
    private static let capTop = 2

    struct Glyph {
        let width: Int
        /// `width` by `lineHeight`, row by row.
        let bits: [Bool]
    }

    private static var cache: [Character: Glyph] = [:]

    static func glyph(_ c: Character) -> Glyph {
        if let glyph = cache[c] { return glyph }
        let glyph = drawn(c) ?? rendered(c)
        cache[c] = glyph
        return glyph
    }

    /// How wide `text` is, in pixels, with a pixel between letters.
    static func width(_ text: String) -> Int {
        var total = 0
        for c in text { total += glyph(c).width + 1 }
        return max(0, total - 1)
    }

    /// `text`, cut short with an ellipsis where it is wider than `maxWidth`.
    static func fit(_ text: String, _ maxWidth: Int) -> String {
        guard width(text) > maxWidth else { return text }
        var out = ""
        let ellipsis = width("…") + 1
        var used = 0
        for c in text {
            let w = glyph(c).width + 1
            if used + w + ellipsis > maxWidth { break }
            out.append(c)
            used += w
        }
        return out.trimmingCharacters(in: .whitespaces) + "…"
    }

    /// Paint `text` into the room with its top left at `x`, `y`.
    static func draw(_ text: String, in canvas: inout RoomCanvas, x: Int, y: Int, color: Pixel, shadow: Pixel? = nil) {
        var cx = x
        for c in text {
            let g = glyph(c)
            for gy in 0..<lineHeight {
                for gx in 0..<g.width where g.bits[gy * g.width + gx] {
                    if let shadow { canvas[cx + gx + 1, y + gy + 1] = shadow }
                    canvas[cx + gx, y + gy] = color
                }
            }
            cx += g.width + 1
        }
    }

    /// `text` as a picture one pixel to a pixel, clear but for the letters,
    /// for the popup to scale up. Bold draws each letter twice, a pixel apart.
    static func image(_ text: String, color: Pixel, bold: Bool = false) -> (image: CGImage, width: Int)? {
        let w = width(text) + (bold ? 1 : 0)
        guard w > 0 else { return nil }
        let h = lineHeight
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        var cx = 0
        for c in text {
            let g = glyph(c)
            for gy in 0..<h {
                for gx in 0..<g.width where g.bits[gy * g.width + gx] {
                    for dx in 0...(bold ? 1 : 0) {
                        let i = (gy * w + cx + gx + dx) * 4
                        guard i + 3 < bytes.count else { continue }
                        bytes[i] = color.r
                        bytes[i + 1] = color.g
                        bytes[i + 2] = color.b
                        bytes[i + 3] = 255
                    }
                }
            }
            cx += g.width + 1
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { return nil }
        return (image, w)
    }

    /// A letter from the table, trimmed to its own width but for the digits,
    /// which keep all five so a time doesn't shuffle as it changes.
    private static func drawn(_ c: Character) -> Glyph? {
        if c == " " { return Glyph(width: 3, bits: Array(repeating: false, count: 3 * lineHeight)) }
        guard let rows = table[c] else { return nil }
        let cols = rows.map { Array($0) }
        let full = cols.map(\.count).max() ?? 5
        var first = 0, last = full - 1
        if !c.isNumber {
            func used(_ col: Int) -> Bool { cols.contains { col < $0.count && $0[col] == "#" } }
            while first < last, !used(first) { first += 1 }
            while last > first, !used(last) { last -= 1 }
        }
        let w = last - first + 1
        var bits = Array(repeating: false, count: w * lineHeight)
        for (r, row) in cols.enumerated() where capTop + r < lineHeight {
            for col in first...last where col < row.count && row[col] == "#" {
                bits[(capTop + r) * w + col - first] = true
            }
        }
        return Glyph(width: w, bits: bits)
    }

    /// A letter the table hasn't got, from the system font, its edges hard.
    private static func rendered(_ c: Character) -> Glyph {
        let font = CTFontCreateUIFontForLanguage(.system, 11, "zh-Hant" as CFString)
            ?? CTFontCreateWithName("PingFangTC-Regular" as CFString, 11, nil)
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true,
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: String(c), attributes: attributes))
        let w = max(2, Int(CTLineGetTypographicBounds(line, nil, nil, nil).rounded(.up)))
        let h = lineHeight
        var gray = [UInt8](repeating: 0, count: w * h)
        gray.withUnsafeMutableBytes { raw in
            guard let context = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
            else { return }
            context.setShouldAntialias(false)
            context.setAllowsAntialiasing(false)
            context.setShouldSmoothFonts(false)
            context.setFillColor(gray: 1, alpha: 1)
            context.textPosition = CGPoint(x: 0, y: 2)
            CTLineDraw(line, context)
        }
        return Glyph(width: w, bits: gray.map { $0 > 110 })
    }

    // Seven rows of five, and nine for a letter with a tail.
    private static let table: [Character: [String]] = [
        "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
        "B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
        "C": [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."],
        "D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
        "E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
        "F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
        "G": [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".####"],
        "H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
        "I": ["###", ".#.", ".#.", ".#.", ".#.", ".#.", "###"],
        "J": ["..###", "...#.", "...#.", "...#.", "...#.", "#..#.", ".##.."],
        "K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
        "L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
        "M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
        "N": ["#...#", "#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#"],
        "O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
        "P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
        "Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
        "R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
        "S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
        "T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
        "U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
        "V": ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
        "W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "#.#.#", ".#.#."],
        "X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
        "Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
        "Z": ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
        "a": [".....", ".....", ".###.", "....#", ".####", "#...#", ".####"],
        "b": ["#....", "#....", "####.", "#...#", "#...#", "#...#", "####."],
        "c": [".....", ".....", ".###.", "#....", "#....", "#...#", ".###."],
        "d": ["....#", "....#", ".####", "#...#", "#...#", "#...#", ".####"],
        "e": [".....", ".....", ".###.", "#...#", "#####", "#....", ".###."],
        "f": ["..##.", ".#..#", ".#...", "###..", ".#...", ".#...", ".#..."],
        "g": [".....", ".....", ".####", "#...#", "#...#", "#...#", ".####", "....#", ".###."],
        "h": ["#....", "#....", "####.", "#...#", "#...#", "#...#", "#...#"],
        "i": [".#.", "...", "##.", ".#.", ".#.", ".#.", "###"],
        "j": ["...#", "....", "..##", "...#", "...#", "...#", "...#", "#..#", ".##."],
        "k": ["#....", "#....", "#..#.", "#.#..", "##...", "#.#..", "#..#."],
        "l": ["##.", ".#.", ".#.", ".#.", ".#.", ".#.", "###"],
        "m": [".....", ".....", "##.#.", "#.#.#", "#.#.#", "#.#.#", "#.#.#"],
        "n": [".....", ".....", "####.", "#...#", "#...#", "#...#", "#...#"],
        "o": [".....", ".....", ".###.", "#...#", "#...#", "#...#", ".###."],
        "p": [".....", ".....", "####.", "#...#", "#...#", "#...#", "####.", "#....", "#...."],
        "q": [".....", ".....", ".####", "#...#", "#...#", "#...#", ".####", "....#", "....#"],
        "r": [".....", ".....", "#.##.", "##..#", "#....", "#....", "#...."],
        "s": [".....", ".....", ".####", "#....", ".###.", "....#", "####."],
        "t": [".#..", ".#..", "###.", ".#..", ".#..", ".#.#", "..#."],
        "u": [".....", ".....", "#...#", "#...#", "#...#", "#..##", ".##.#"],
        "v": [".....", ".....", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
        "w": [".....", ".....", "#...#", "#...#", "#.#.#", "#.#.#", ".#.#."],
        "x": [".....", ".....", "#...#", ".#.#.", "..#..", ".#.#.", "#...#"],
        "y": [".....", ".....", "#...#", "#...#", "#...#", "#...#", ".####", "....#", ".###."],
        "z": [".....", ".....", "#####", "...#.", "..#..", ".#...", "#####"],
        "0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
        "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
        "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
        "3": ["#####", "...#.", "..#..", "...#.", "....#", "#...#", ".###."],
        "4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
        "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
        "6": ["..##.", ".#...", "#....", "####.", "#...#", "#...#", ".###."],
        "7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
        "8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
        "9": [".###.", "#...#", "#...#", ".####", "....#", "...#.", ".##.."],
        ".": [".", ".", ".", ".", ".", ".", "#"],
        ",": ["..", "..", "..", "..", "..", ".#", ".#", "#."],
        ":": [".", "#", ".", ".", ".", "#", "."],
        ";": ["..", ".#", "..", "..", "..", ".#", ".#", "#."],
        "-": ["....", "....", "....", "####", "....", "....", "...."],
        "+": [".....", "..#..", "..#..", "#####", "..#..", "..#..", "....."],
        "=": [".....", ".....", "#####", ".....", "#####", ".....", "....."],
        "/": ["....#", "....#", "...#.", "..#..", ".#...", "#....", "#...."],
        "(": ["..#", ".#.", "#..", "#..", "#..", ".#.", "..#"],
        ")": ["#..", ".#.", "..#", "..#", "..#", ".#.", "#.."],
        "[": ["##", "#.", "#.", "#.", "#.", "#.", "##"],
        "]": ["##", ".#", ".#", ".#", ".#", ".#", "##"],
        "!": ["#", "#", "#", "#", "#", ".", "#"],
        "?": [".###.", "#...#", "....#", "...#.", "..#..", ".....", "..#.."],
        "'": ["#", "#", ".", ".", ".", ".", "."],
        "’": ["#", "#", ".", ".", ".", ".", "."],
        "\"": ["#.#", "#.#", "...", "...", "...", "...", "..."],
        "&": [".##..", "#..#.", "#.#..", ".#...", "#.#.#", "#..#.", ".##.#"],
        "%": ["##...", "##..#", "...#.", "..#..", ".#...", "#..##", "...##"],
        "#": [".#.#.", ".#.#.", "#####", ".#.#.", "#####", ".#.#.", ".#.#."],
        "@": [".###.", "#...#", "#.###", "#.#.#", "#.###", "#....", ".###."],
        "*": [".....", "..#..", "#.#.#", ".###.", "#.#.#", "..#..", "....."],
        "<": ["...#", "..#.", ".#..", "#...", ".#..", "..#.", "...#"],
        ">": ["#...", ".#..", "..#.", "...#", "..#.", ".#..", "#..."],
        "_": [".....", ".....", ".....", ".....", ".....", ".....", "#####"],
        "°": [".#.", "#.#", ".#.", "...", "...", "...", "..."],
        "·": [".", ".", ".", "#", ".", ".", "."],
        "…": [".....", ".....", ".....", ".....", ".....", ".....", "#.#.#"],
        "–": ["....", "....", "....", "####", "....", "....", "...."],
        "—": [".....", ".....", ".....", "#####", ".....", ".....", "....."],
        "♥": [".....", ".#.#.", "#####", "#####", ".###.", "..#..", "....."],
        "♪": ["..##", "..#.", "..#.", "..#.", "###.", "###.", "...."],
        "×": [".....", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "....."],
        "▶": ["#...", "##..", "###.", "####", "###.", "##..", "#..."],
        "◀": ["...#", "..##", ".###", "####", ".###", "..##", "...#"],
        "❚": ["##.##", "##.##", "##.##", "##.##", "##.##", "##.##", "##.##"],
        "✓": [".....", "....#", "...#.", "#.#..", ".#...", ".....", "....."],
        "☐": ["#####", "#...#", "#...#", "#...#", "#...#", "#...#", "#####"],
        "☑": ["#####", "#...#", "#..##", "##.##", "#.#.#", "#...#", "#####"],
    ]
}
