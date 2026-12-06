import Foundation

/* The people and the cat in the room, drawn a pixel at a time. Nobody here
   is anyone's character: three girls of the app's own, made in the mood of
   a late-night bedroom drawn in pixels: heavy fringes, half-shut eyes, big
   hoodies, a black cat with lamps for eyes. Each is a head drawn by hand,
   on a twelve by eleven grid, on a body put together in code for whatever
   they are doing: standing, walking, sitting, dancing, waving, reading. */
struct Sprite {
    let width: Int
    let height: Int
    var cells: [Pixel?]

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        cells = Array(repeating: nil, count: width * height)
    }

    subscript(x: Int, y: Int) -> Pixel? {
        get { x >= 0 && y >= 0 && x < width && y < height ? cells[y * width + x] : nil }
        set { if x >= 0 && y >= 0 && x < width && y < height { cells[y * width + x] = newValue } }
    }

    mutating func fill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: Pixel?) {
        for yy in y..<(y + h) { for xx in x..<(x + w) { self[xx, yy] = color } }
    }

    /// Facing the other way.
    func mirrored() -> Sprite {
        var out = Sprite(width: width, height: height)
        for y in 0..<height { for x in 0..<width { out[width - 1 - x, y] = self[x, y] } }
        return out
    }

    /// The top `rows` only.
    func cropped(to rows: Int) -> Sprite {
        var out = Sprite(width: width, height: rows)
        for y in 0..<min(rows, height) { for x in 0..<width { out[x, y] = self[x, y] } }
        return out
    }

    /// A pixel's line of `ink` all round, a pixel bigger each way: what keeps
    /// a figure from melting into a dark floor or a bright rug.
    func outlined(_ ink: Pixel) -> Sprite {
        var out = Sprite(width: width + 2, height: height + 2)
        for y in 0..<height { for x in 0..<width where self[x, y] != nil {
            for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] where self[x + dx, y + dy] == nil {
                out[x + 1 + dx, y + 1 + dy] = ink
            }
        } }
        for y in 0..<height { for x in 0..<width { if let c = self[x, y] { out[x + 1, y + 1] = c } } }
        return out
    }

    /// The pixels of `base` with nothing above them lit in `light`: moonlight
    /// along a black cat's back.
    func rimmed(_ base: Pixel, _ light: Pixel) -> Sprite {
        var out = self
        for y in 0..<height { for x in 0..<width where self[x, y] == base && self[x, y - 1] == nil {
            out[x, y] = light
        } }
        return out
    }

    /// From rows of characters, each a colour from `key`; anything else is clear.
    init(_ rows: [String], _ key: [Character: Pixel]) {
        let grid = rows.map { Array($0) }
        self.init(width: grid.map(\.count).max() ?? 0, height: grid.count)
        for (y, row) in grid.enumerated() { for (x, c) in row.enumerated() { self[x, y] = key[c] } }
    }
}

// MARK: - People

struct Look: Equatable {
    enum Hair { case long, bob, buns }
    var hair: Hair
    var hairColor: Pixel
    var hairLight: Pixel
    var streak: Pixel
    var skin = Pixel(0xF7DDEC)
    var skinShade = Pixel(0xD2A6CF)
    var eye: Pixel
    var top: Pixel
    var topShade: Pixel
    var trim: Pixel
    var legs: Pixel
    var shoes: Pixel
    /// Sleeves past the hands, and a hoodie down to the thighs.
    var oversized = false
    var book = Pixel(0xFF5FC8)

    /// The one who lives here: a long dark fringe with pink underneath, and
    /// a pale hoodie three sizes too big.
    static let mina = Look(hair: .long, hairColor: Pixel(0x2A1840), hairLight: Pixel(0x5B3D8F), streak: Pixel(0xFF5FC8),
                           eye: Pixel(0xD65CFF), top: Pixel(0xDCD3F4), topShade: Pixel(0xA597D4), trim: Pixel(0x7D6BC0),
                           legs: Pixel(0x2B1F45), shoes: Pixel(0xF2EDFF), oversized: true)
    /// A friend: a navy bob and a purple jacket with yellow trim.
    static let ren = Look(hair: .bob, hairColor: Pixel(0x1D2A4A), hairLight: Pixel(0x3F5C9A), streak: Pixel(0x1D2A4A),
                          eye: Pixel(0x5EF2FF), top: Pixel(0x4A2F8A), topShade: Pixel(0x2F1D5C), trim: Pixel(0xFFD35E),
                          legs: Pixel(0x17142A), shoes: Pixel(0xFF5FC8), book: Pixel(0x5EF2FF))
    /// Another: pink hair up in buns and a teal hoodie.
    static let sora = Look(hair: .buns, hairColor: Pixel(0xE07FCB), hairLight: Pixel(0xFFC4EE), streak: Pixel(0xB9529F),
                           eye: Pixel(0x7A5CFF), top: Pixel(0x1F7A80), topShade: Pixel(0x14545C), trim: Pixel(0xFF8FD6),
                           legs: Pixel(0xD9D2F2), shoes: Pixel(0x2A1D3F), book: Pixel(0xFFE36E))
}

enum PersonPose: Equatable {
    case stand
    case walk(Int)
    /// On the floor, legs out in front.
    case sit
    /// From behind, at the desk: the chair hides the legs.
    case chair
    /// From behind, standing: looking out of the window.
    case back
    case dance(Int)
    case wave(Int)
    case read
    /// The head alone, eyes shut: in bed under the covers.
    case asleep
}

enum Sprites {
    static let ink = Pixel(0x07040D)
    private static let lid = Pixel(0x1A0F2A)

    /* Heads, twelve across. H hair, h its shine, p the colour underneath,
       S skin, s its shade, E lash and lid, e the eye, w its glint, b blush,
       m mouth. Rows past the eleventh are hair hanging down the back. */
    private static func headRows(_ hair: Look.Hair) -> [String] {
        switch hair {
        case .long:
            return ["...HHHHHH...",
                    ".HHHHhhHHHH.",
                    "HHHhhHHHHHHH",
                    "HHHHHHHHHHHH",
                    "HHHHHHHHHHHH",
                    "HHHHHHHHHHHH",
                    "HHSEEsSEESHH",
                    "HHSeeSSeeSHH",
                    "HpSbSSSSbSpH",
                    "HpSSSmmSSSpH",
                    "Hp.sSSSSs.pH",
                    "Hp...SS...pH",
                    "Hp........pH",
                    "Hp........pH",
                    "H..........H"]
        case .bob:
            return ["...HHHHHH...",
                    ".HHHHHHHHHH.",
                    "HHHhhHHHHHHH",
                    "HHhHHHHHHHHH",
                    "HHHHHHHHSSHH",
                    "HHHHHHSSSSHH",
                    "HHSEESSEESHH",
                    "HHSewSSewSHH",
                    "HHSbSSSSbSHH",
                    "HHSSSmmSSSHH",
                    "HH.sSSSSs.HH",
                    ".....SS....."]
        case .buns:
            return [".HH......HH.",
                    "HhHHHHHHHHhH",
                    "HHHhHHHHHHHH",
                    "HHHHHHHHHHHH",
                    "HHSHHSHHSHHH",
                    "HSSSSSSSSSSH",
                    "HSSEESSEESSH",
                    "HSSewSSewSSH",
                    "HSbSSSSSSbSH",
                    "HSSSSmmSSSSH",
                    "p.sSSSSSSs.p",
                    "p....SS....p",
                    "p..........p"]
        }
    }

    static func person(_ look: Look, _ pose: PersonPose, blink: Bool, facing: Int) -> Sprite {
        var s = Sprite(width: 12, height: 25)
        let behind = pose == .chair || pose == .back
        let hem = look.oversized ? 19 : 18
        let handColor = look.oversized ? look.topShade : look.skin

        if pose != .asleep {
            // the hoodie
            s.fill(2, 11, 8, hem - 10, look.top)
            s.fill(2, 11, 1, hem - 10, look.topShade)
            s.fill(9, 11, 1, hem - 10, look.topShade)
            s.fill(2, hem, 8, 1, look.topShade)
            if behind {
                s.fill(3, 11, 6, 2, look.topShade)
                s.fill(4, 13, 4, 1, look.topShade)
            } else {
                s.fill(3, 11, 6, 1, look.trim)
                s[4, 12] = look.trim; s[7, 12] = look.trim; s[4, 13] = look.trim; s[7, 13] = look.trim
                s.fill(3, 16, 6, 1, look.topShade)
            }

            // the arms, as the pose has them
            func down(_ x: Int) {
                s.fill(x, 12, 1, hem - 12, look.top)
                s[x, hem] = handColor
            }
            func up(_ x: Int, hand: Int) {
                s.fill(x, 5, 1, 7, look.top)
                s[hand, 4] = handColor
            }
            switch pose {
            case .dance(let f):
                if f % 2 == 0 { up(1, hand: 1); down(10) } else { down(1); up(10, hand: 10) }
            case .wave(let f):
                down(1)
                up(10, hand: f % 2 == 0 ? 10 : 11)
            case .read:
                s.fill(1, 12, 1, 4, look.top)
                s.fill(10, 12, 1, 4, look.top)
                s.fill(3, 14, 6, 4, look.book)
                s.fill(5, 14, 2, 4, look.book.mixed(Pixel(0xFFFFFF), 0.5))
                s[2, 16] = handColor
                s[9, 16] = handColor
            default:
                down(1)
                down(10)
            }

            // the legs
            let top = hem + 1
            switch pose {
            case .sit:
                s.fill(4, top, 7, 2, look.legs)
                s.fill(11, top, 1, 2, look.shoes)
            case .chair:
                break
            default:
                var left = 0, right = 0
                if case .walk(let f) = pose { (left, right) = [(0, 0), (-1, 1), (0, 0), (1, -1)][f % 4] }
                if case .dance(let f) = pose, f % 2 == 1 { (left, right) = (-1, 1) }
                for (x, shift) in [(3, left), (7, right)] {
                    s.fill(x, top, 2, 2, look.legs)
                    s.fill(x + shift, top + 2, 2, 23 - top - 1, look.legs)
                    s.fill(x + shift, 24, 2, 1, look.shoes)
                    s[x + shift + 2, 24] = look.shoes
                }
            }
        }

        // the head, over the hood
        let key: [Character: Pixel] = [
            "H": look.hairColor, "h": look.hairLight, "p": look.streak,
            "S": look.skin, "s": look.skinShade, "E": lid, "e": look.eye, "w": Pixel(0xFFFFFF),
            "b": Pixel(0xFF9CCC), "m": Pixel(0x9B4F73),
        ]
        let shut = blink || pose == .read || pose == .asleep
        for (y, row) in headRows(look.hair).enumerated() {
            for (x, c) in row.enumerated() {
                var c = c
                if behind, y <= 10, "SsEewbmp".contains(c) { c = "H" }
                if shut, !behind, y == 6, "Ee".contains(c) { c = "S" }
                if shut, !behind, y == 7, "Eew".contains(c) { c = "E" }
                // the arms raised in front of hair hanging down
                if let color = key[c], !(y >= 11 && s[x, y] == look.top && (x == 1 || x == 10)) { s[x, y] = color }
            }
        }
        if behind, look.hair == .long { s.fill(2, 11, 8, 4, look.hairColor) }
        // a raised arm goes over the hair
        if case .dance(let f) = pose { s.fill(f % 2 == 0 ? 1 : 10, 5, 1, 6, look.top) }
        if case .wave = pose { s.fill(10, 5, 1, 6, look.top) }

        switch pose {
        case .asleep: s = s.cropped(to: 11)
        case .chair: s = s.cropped(to: hem + 1)
        case .sit: s = s.cropped(to: hem + 3)
        default: break
        }
        let drawn = facing < 0 ? s.mirrored() : s
        return drawn.outlined(ink)
    }

    // MARK: The cat

    enum CatPose: Equatable {
        case walk(Int)
        case sit
        case curl
    }

    private static let catKey: [Character: Pixel] = ["K": Pixel(0x140D20), "e": Pixel(0xFFE36E), "n": Pixel(0xFF7AB8)]

    static func cat(_ pose: CatPose, blink: Bool, facing: Int) -> Sprite {
        var rows: [String]
        switch pose {
        case .walk(let f):
            rows = [".........K.K",
                    "K........KKK",
                    "K........KeK",
                    ".K.KKKKKKKKn",
                    "..KKKKKKKKK.",
                    "..KKKKKKKK..",
                    f % 2 == 0 ? "..K.K..K.K.." : "...KK...KK..",
                    f % 2 == 0 ? "..K.K..K.K.." : "..K..K.K..K."]
        case .sit:
            rows = ["......K.K.",
                    "......KKK.",
                    "......KeK.",
                    ".....KKKn.",
                    "....KKKKK.",
                    "...KKKKKK.",
                    "KK.KKKKKK.",
                    ".KKKK.KK.."]
        case .curl:
            rows = ["....K.K...",
                    "..KKKKKKK.",
                    ".KKKKKKKKK",
                    ".KKKKKKKKK",
                    "KKKKKKKKK."]
        }
        if blink { rows = rows.map { $0.replacingOccurrences(of: "e", with: "K") } }
        let s = Sprite(rows, catKey).rimmed(Pixel(0x140D20), Pixel(0x8A70D8))
        return facing < 0 ? s.mirrored() : s
    }

    // MARK: Little things

    static let heart = Sprite([".#.#.", "#####", "#####", ".###.", "..#.."], ["#": Pixel(0xFF5FC8)])
    static let zee = Sprite(["###", "..#", ".#.", "#..", "###"], ["#": Pixel(0xB79CFF)])
    static func note(_ color: Pixel) -> Sprite { Sprite(["..##", "..#.", "..#.", "###.", "###."], ["#": color]) }
    static let bang = Sprite(["#", "#", "#", ".", "#"], ["#": Pixel(0xFFE36E)])
    static let dots = Sprite([".#####.", "#######", "#.#.#.#", "#######", ".#####.", "..#...."],
                             ["#": Pixel(0xF2EDFF)])
    static func bird(_ frame: Int) -> Sprite {
        Sprite(frame % 2 == 0 ? ["#...#", ".#.#.", "..#.."] : [".....", ".###.", "#.#.#"], ["#": Pixel(0x0B0714)])
    }
}
