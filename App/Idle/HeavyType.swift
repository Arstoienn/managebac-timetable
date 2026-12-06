import CoreGraphics
import CoreText
import Foundation

/* The clock's lettering, and the date's: the heavy white gothic of the
   late-night poster art the room takes after, drawn with its edges left
   hard so it is pixels like the rest of the room. Hiragino Sans W7 is the
   face — it comes with the iPad — and the room leans it forward, splits a
   pixel of pink off one side and cyan off the other, and drops a hard shadow
   under it (RoomPainter). */
enum HeavyType {
    static let face = "HiraginoSans-W7"

    struct Mask {
        let width: Int
        let height: Int
        var bits: [Bool]

        init(width: Int, height: Int) {
            self.width = width
            self.height = height
            bits = Array(repeating: false, count: max(0, width * height))
        }

        subscript(x: Int, y: Int) -> Bool {
            get { x >= 0 && y >= 0 && x < width && y < height && bits[y * width + x] }
            set { if x >= 0 && y >= 0 && x < width && y < height { bits[y * width + x] = newValue } }
        }
    }

    private static func font(_ size: CGFloat) -> CTFont {
        CTFontCreateWithName(face as CFString, size, nil)
    }

    private static func line(_ text: String, _ font: CTFont) -> CTLine {
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true,
        ]
        return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
    }

    /// Rows a line takes: the capitals' height and a pixel either side for
    /// the round letters, which go a little over.
    static func height(_ size: CGFloat) -> Int {
        Int(CTFontGetCapHeight(font(size)).rounded(.up)) + 3
    }

    static func width(_ text: String, _ size: CGFloat) -> Int {
        Int(CTLineGetTypographicBounds(line(text, font(size)), nil, nil, nil).rounded(.up)) + 2
    }

    /// The widest a digit gets at `size`, so a time keeps still as it changes.
    static func digitWidth(_ size: CGFloat) -> Int {
        (0...9).map { width(String($0), size) }.max() ?? 1
    }

    /// The clock's width at `size`, its colon included: four digits each in
    /// a digit's width and a colon's, with a pixel between each.
    static func clockWidth(_ size: CGFloat) -> Int {
        4 * digitWidth(size) + width(":", size) + 4
    }

    @MainActor private static var cache: [String: Mask] = [:]

    /// `text` at `size` pixels to the em, hard-edged, its box `height(size)` tall.
    @MainActor
    static func mask(_ text: String, _ size: CGFloat) -> Mask {
        let key = "\(size) \(text)"
        if let kept = cache[key] { return kept }
        let f = font(size)
        let w = width(text, size), h = height(size)
        var gray = [UInt8](repeating: 0, count: w * h)
        gray.withUnsafeMutableBytes { raw in
            guard let context = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
            else { return }
            context.setShouldAntialias(false)
            context.setAllowsAntialiasing(false)
            context.setShouldSmoothFonts(false)
            context.setFillColor(gray: 1, alpha: 1)
            // the baseline a pixel and a half up from the bottom, for what dips below it
            context.textPosition = CGPoint(x: 1, y: 1.5)
            CTLineDraw(line(text, f), context)
        }
        var m = Mask(width: w, height: h)
        m.bits = gray.map { $0 > 110 }
        if cache.count > 64 { cache.removeAll() }
        cache[key] = m
        return m
    }
}
