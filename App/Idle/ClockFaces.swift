import CoreGraphics
import CoreText
import Foundation
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/* Ways of setting the clock on the wall. Each is real type, drawn with its
   edges left hard so it is pixels like the room: Roman numerals cut like an
   inscription, Apple's own face as wide and as heavy as it goes, a face
   squeezed thin and stretched tall, a seventies stack of colours, eighties
   chrome, a hairline modern face, an editorial mix of serif and sans, a
   Swiss stack, pop-art outlines, and a Japanese poster's 時 and 分. */
enum ClockFace: Int, CaseIterable, Identifiable {
    case glitch, roman, wide, tall, seventies, chrome, thin, editorial, swiss, pop, japanese

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .glitch: "Glitch heavy"
        case .roman: "Roman numerals"
        case .wide: "Fat and wide"
        case .tall: "Stretched tall"
        case .seventies: "Seventies stack"
        case .chrome: "Eighties chrome"
        case .thin: "Hairline modern"
        case .editorial: "Editorial"
        case .swiss: "Swiss stack"
        case .pop: "Pop outline"
        case .japanese: "Japanese poster"
        }
    }
}

/// Lettering cropped to its ink, and where its baseline falls in it.
struct Inked {
    var mask: HeavyType.Mask
    /// Rows from the top of the mask down to the baseline.
    var baseline: Int
}

extension HeavyType.Mask {
    /// Every pixel `sx` across and `sy` down, unsmoothed.
    func scaled(_ sx: Double, _ sy: Double) -> HeavyType.Mask {
        var out = HeavyType.Mask(width: max(1, Int(Double(width) * sx)), height: max(1, Int(Double(height) * sy)))
        for y in 0..<out.height { for x in 0..<out.width { out[x, y] = self[Int(Double(x) / sx), Int(Double(y) / sy)] } }
        return out
    }

    /// Leaning forward, a pixel across for every `1 / lean` up.
    func sheared(_ lean: Double) -> HeavyType.Mask {
        let extra = Int(Double(height) * lean)
        var out = HeavyType.Mask(width: width + extra, height: height)
        for y in 0..<height {
            let shift = Int(Double(height - 1 - y) * lean)
            for x in 0..<width where self[x, y] { out[x + shift, y] = true }
        }
        return out
    }

    /// A pixel bigger all round.
    func dilated() -> HeavyType.Mask {
        var out = HeavyType.Mask(width: width + 2, height: height + 2)
        for y in 0..<height { for x in 0..<width where self[x, y] {
            for (dx, dy) in [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)] { out[x + 1 + dx, y + 1 + dy] = true }
        } }
        return out
    }
}

@MainActor
enum Lettering {
    enum Weight { case ultraLight, bold, heavy, black }
    enum Width { case compressed, condensed, standard, expanded }

    enum Face: Hashable {
        case named(String)
        case system(Weight, Width, rounded: Bool)
    }

    private static var cache: [String: Inked] = [:]
    private static var fitted: [String: CGFloat] = [:]

    static func font(_ face: Face, _ size: CGFloat) -> CTFont {
        switch face {
        case .named(let name):
            return CTFontCreateWithName(name as CFString, size, nil)
        case .system(let weight, let width, let rounded):
            #if canImport(UIKit)
            let w: UIFont.Weight = switch weight { case .ultraLight: .ultraLight; case .bold: .bold; case .heavy: .heavy; case .black: .black }
            let wd: UIFont.Width = switch width { case .compressed: .compressed; case .condensed: .condensed; case .standard: .standard; case .expanded: .expanded }
            var font = UIFont.systemFont(ofSize: size, weight: w, width: wd)
            if rounded, let d = font.fontDescriptor.withDesign(.rounded) { font = UIFont(descriptor: d, size: size) }
            return font as CTFont
            #else
            let w: NSFont.Weight = switch weight { case .ultraLight: .ultraLight; case .bold: .bold; case .heavy: .heavy; case .black: .black }
            let wd: NSFont.Width = switch width { case .compressed: .compressed; case .condensed: .condensed; case .standard: .standard; case .expanded: .expanded }
            var font = NSFont.systemFont(ofSize: size, weight: w, width: wd)
            if rounded, let d = font.fontDescriptor.withDesign(.rounded), let r = NSFont(descriptor: d, size: size) { font = r }
            return font as CTFont
            #endif
        }
    }

    /// `text` set in `face` at `size` pixels to the em, hard-edged and cropped to its ink.
    static func ink(_ text: String, _ face: Face, _ size: CGFloat, kern: CGFloat = 0) -> Inked {
        let key = "\(face)|\(size)|\(kern)|\(text)"
        if let kept = cache[key] { return kept }
        let f = font(face, size)
        var attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): f,
            NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true,
        ]
        if kern != 0 { attributes[NSAttributedString.Key(kCTKernAttributeName as String)] = kern }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        let ascent = CTFontGetAscent(f), descent = CTFontGetDescent(f)
        let w = Int(CTLineGetTypographicBounds(line, nil, nil, nil).rounded(.up)) + 10
        let h = Int((ascent + descent).rounded(.up)) + 10
        let below = Int(descent.rounded(.up)) + 5
        var gray = [UInt8](repeating: 0, count: w * h)
        gray.withUnsafeMutableBytes { raw in
            guard let context = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
            else { return }
            context.setShouldAntialias(false)
            context.setAllowsAntialiasing(false)
            context.setShouldSmoothFonts(false)
            context.setFillColor(gray: 1, alpha: 1)
            context.textPosition = CGPoint(x: 5, y: CGFloat(below))
            CTLineDraw(line, context)
        }
        var minX = w, maxX = -1, minY = h, maxY = -1
        for y in 0..<h { for x in 0..<w where gray[y * w + x] > 110 {
            minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
        } }
        guard maxX >= minX else { return Inked(mask: HeavyType.Mask(width: 1, height: 1), baseline: 1) }
        var m = HeavyType.Mask(width: maxX - minX + 1, height: maxY - minY + 1)
        for y in minY...maxY { for x in minX...maxX where gray[y * w + x] > 110 { m[x - minX, y - minY] = true } }
        let inked = Inked(mask: m, baseline: h - below - minY)
        if cache.count > 800 { cache.removeAll() }
        cache[key] = inked
        return inked
    }

    /// The biggest size `build` can be set at and still fit `box`, kept for next time.
    static func fit(_ key: String, _ box: (w: Int, h: Int), _ build: (CGFloat) -> Composition) -> CGFloat {
        let full = "\(key) \(box.w)x\(box.h)"
        if let size = fitted[full] { return size }
        var size: CGFloat = 90
        while size > 8 {
            let c = build(size)
            if c.width <= box.w && c.height <= box.h { break }
            size -= 1
        }
        fitted[full] = size
        return size
    }
}

/// Pieces of lettering laid out together.
struct Composition {
    enum Role { case main, accent, rule }

    struct Part {
        var mask: HeavyType.Mask
        var x: Int
        var y: Int
        var role: Role
    }

    var parts: [Part] = []
    var width = 0
    var height = 0

    mutating func add(_ mask: HeavyType.Mask, x: Int, y: Int, _ role: Role) {
        parts.append(Part(mask: mask, x: x, y: y, role: role))
        width = max(width, x + mask.width)
        height = max(height, y + mask.height)
    }

    /// Side by side on one baseline, `gap` apart.
    static func row(_ items: [(Inked, Role)], gap: Int) -> Composition {
        let above = items.map(\.0.baseline).max() ?? 0
        var c = Composition()
        var x = 0
        for (inked, role) in items {
            c.add(inked.mask, x: x, y: above - inked.baseline, role)
            x += inked.mask.width + gap
        }
        return c
    }

    /// One over another, `gap` apart, centred or flush left.
    static func stack(_ items: [Composition], gap: Int, centred: Bool) -> Composition {
        let w = items.map(\.width).max() ?? 0
        var c = Composition()
        var y = 0
        for item in items {
            let dx = centred ? (w - item.width) / 2 : 0
            for p in item.parts { c.add(p.mask, x: p.x + dx, y: p.y + y, p.role) }
            y += item.height + gap
        }
        return c
    }

    static func rule(_ width: Int, _ role: Role = .rule) -> Composition {
        var m = HeavyType.Mask(width: max(1, width), height: 1)
        for x in 0..<m.width { m[x, 0] = true }
        var c = Composition()
        c.add(m, x: 0, y: 0, role)
        return c
    }
}

// MARK: - Setting and painting

extension ClockFace {
    static func roman(_ n: Int) -> String {
        guard n > 0 else { return "N" }
        let table: [(Int, String)] = [(50, "L"), (40, "XL"), (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")]
        var n = n, out = ""
        for (value, letters) in table { while n >= value { out += letters; n -= value } }
        return out
    }

    /// How much of the wall above the date it may take: the tall and stacked ones all of it.
    var fillsHeight: Bool {
        switch self {
        case .roman, .tall, .swiss, .editorial: true
        default: false
        }
    }

    @MainActor
    func compose(hour: Int, minute: Int, size s: CGFloat) -> Composition {
        let hh = String(format: "%02d", hour), mm = String(format: "%02d", minute)
        let time = "\(hh):\(mm)"
        switch self {
        case .glitch:
            return Composition.row([(Lettering.ink(time, .named(HeavyType.face), s), .main)], gap: 0)
        case .roman:
            let top = Lettering.ink(Self.roman(hour), .named("Didot-Bold"), s, kern: s * 0.06)
            let bottom = Lettering.ink(Self.roman(minute), .named("Didot-Bold"), (s * 0.6).rounded(), kern: s * 0.05)
            let w = max(top.mask.width, bottom.mask.width)
            return Composition.stack([
                Composition.rule(w + 8),
                Composition.row([(top, .main)], gap: 0),
                Composition.rule(w / 2),
                Composition.row([(bottom, .accent)], gap: 0),
                Composition.rule(w + 8),
            ], gap: max(2, Int(s * 0.12)), centred: true)
        case .wide:
            return Composition.row([(Lettering.ink(time, .system(.black, .expanded, rounded: false), s, kern: -s * 0.02), .main)], gap: 0)
        case .tall:
            let i = Lettering.ink(time, .system(.black, .compressed, rounded: false), s, kern: s * 0.02)
            return Composition.row([(Inked(mask: i.mask.scaled(1, 1.8), baseline: Int(Double(i.baseline) * 1.8)), .main)], gap: 0)
        case .seventies:
            return Composition.row([(Lettering.ink(time, .system(.black, .standard, rounded: true), s, kern: -s * 0.03), .main)], gap: 0)
        case .chrome:
            let i = Lettering.ink(time, .named("Futura-CondensedExtraBold"), s, kern: s * 0.02)
            return Composition.row([(Inked(mask: i.mask.sheared(0.22), baseline: i.baseline), .main)], gap: 0)
        case .thin:
            return Composition.row([(Lettering.ink(time, .named("HelveticaNeue-Thin"), s, kern: s * 0.02), .main)], gap: 0)
        case .editorial:
            let h = Lettering.ink(hh, .named("Didot-Bold"), s)
            let m = Lettering.ink(mm, .system(.black, .condensed, rounded: false), (s * 0.5).rounded())
            var c = Composition()
            c.add(h.mask, x: 0, y: 0, .main)
            let x = h.mask.width + max(3, Int(s * 0.08))
            c.add(HeavyType.Mask(width: 1, height: h.mask.height).filled(), x: x, y: 0, .rule)
            let mx = x + max(3, Int(s * 0.08))
            c.add(m.mask, x: mx, y: 0, .accent)
            c.add(HeavyType.Mask(width: m.mask.width, height: 1).filled(), x: mx, y: m.mask.height + 2, .rule)
            return c
        case .swiss:
            let font = Lettering.Face.named("HelveticaNeue-Bold")
            let top = Composition.row([(Lettering.ink(hh, font, s, kern: -s * 0.06), .main),
                                       (Lettering.ink(".", font, s), .accent)], gap: max(1, Int(s * 0.03)))
            let bottom = Composition.row([(Lettering.ink(mm, font, s, kern: -s * 0.06), .main)], gap: 0)
            return Composition.stack([top, bottom], gap: max(2, Int(s * 0.1)), centred: false)
        case .pop:
            return Composition.row([(Lettering.ink(time, .system(.black, .standard, rounded: false), s, kern: s * 0.04), .main)], gap: 0)
        case .japanese:
            let num = Lettering.Face.named("HiraMinProN-W6")
            let small = (s * 0.42).rounded()
            return Composition.row([
                (Lettering.ink(hh, num, s), .main), (Lettering.ink("時", num, small), .accent),
                (Lettering.ink(mm, num, s), .main), (Lettering.ink("分", num, small), .accent),
            ], gap: max(2, Int(s * 0.06)))
        }
    }
}

extension HeavyType.Mask {
    func filled() -> HeavyType.Mask {
        var m = self
        for i in m.bits.indices { m.bits[i] = true }
        return m
    }
}

extension RoomPainter {
    /// The clock in one of the faces other than the first, its foot on the
    /// line the date hangs from.
    func paintFace(_ c: inout RoomCanvas, _ face: ClockFace, clock: String, time: Double) {
        let parts = clock.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return }
        let area = face.fillsHeight ? layout.clockAreaTall : layout.clockArea
        let box = (w: area.w, h: area.h)
        let size = Lettering.fit("\(face)", box) { size in
            face.compose(hour: face == .roman ? 23 : 20, minute: face == .roman ? 38 : 48, size: size)
        }
        let comp = face.compose(hour: parts[0], minute: parts[1], size: size)
        let ox = area.midX - comp.width / 2, oy = area.maxY - comp.height

        func stamp(_ p: Composition.Part, dx: Int = 0, dy: Int = 0, _ color: (Int, Int) -> Pixel?) {
            for y in 0..<p.mask.height { for x in 0..<p.mask.width where p.mask[x, y] {
                if let col = color(x, y) { c[ox + p.x + x + dx, oy + p.y + y + dy] = col }
            } }
        }
        let white = Pixel(0xFFFFFF), pink = Pixel(0xFF4FBF), cyan = Pixel(0x38F0FF)

        switch face {
        case .glitch:
            break
        case .roman:
            let ivory = Pixel(0xF2E6C8), gold = Pixel(0xC9A75E)
            for p in comp.parts { stamp(p, dx: 1, dy: 1) { _, _ in C.shadow } }
            for p in comp.parts { stamp(p) { _, _ in p.role == .main ? ivory : gold } }
        case .wide, .japanese, .editorial:
            for p in comp.parts where p.role != .rule { stamp(p, dx: 2, dy: 2) { _, _ in C.shadow } }
            for p in comp.parts { stamp(p) { _, _ in p.role == .main ? white : pink } }
        case .tall:
            for p in comp.parts { stamp(p, dx: 4, dy: 3) { _, _ in pink } }
            for p in comp.parts { stamp(p, dx: 2, dy: 1) { _, _ in C.shadow } }
            for p in comp.parts { stamp(p) { _, _ in white } }
        case .seventies:
            let stripes = [Pixel(0x5A2A9A), Pixel(0xC23BD4), Pixel(0xFF4F7B), Pixel(0xFF8A3D), Pixel(0xFFC93C)]
            for (k, col) in stripes.enumerated().reversed() {
                for p in comp.parts { stamp(p, dx: k + 1, dy: k + 1) { _, _ in col } }
            }
            for p in comp.parts { stamp(p) { _, _ in Pixel(0xFFF2D8) } }
        case .chrome:
            for p in comp.parts {
                let outline = p.mask.dilated()
                stamp(Composition.Part(mask: outline, x: p.x - 1, y: p.y - 1, role: .rule), dx: 2, dy: 2) { _, _ in C.shadow }
                stamp(Composition.Part(mask: outline, x: p.x - 1, y: p.y - 1, role: .rule)) { _, _ in Pixel(0x1B1440) }
                let h = Double(p.mask.height)
                stamp(p) { _, y in
                    let t = Double(y) / h
                    return t < 0.14 ? white : t < 0.32 ? Pixel(0xCFF3FF) : t < 0.5 ? Pixel(0x7FC7FF)
                        : t < 0.56 ? Pixel(0x2B1A6E) : t < 0.7 ? Pixel(0xFF9AD5) : t < 0.86 ? pink : Pixel(0xC23BD4)
                }
            }
        case .thin:
            for p in comp.parts { stamp(p) { _, _ in white } }
        case .swiss:
            for p in comp.parts { stamp(p) { _, _ in p.role == .main ? white : pink } }
        case .pop:
            for p in comp.parts {
                stamp(p, dx: 3, dy: 3) { _, _ in cyan }
                let ring = p.mask.dilated().dilated()
                stamp(Composition.Part(mask: ring, x: p.x - 2, y: p.y - 2, role: .rule)) { x, y in
                    p.mask[x - 2, y - 2] ? nil : pink
                }
            }
        }
    }
}
