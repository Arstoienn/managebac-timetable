import Foundation

/* The room's colours, all in one place so a style can change any of them.
   The values here are the first room's: a bedroom at midnight. */
struct RoomPalette {

    var ink = Pixel(0x07040D)
    var wall = [Pixel(0x0E0820), Pixel(0x150C2B), Pixel(0x1C1238), Pixel(0x241845)]
    var wallStripe = Pixel(0x281B4C)
    var skirting = Pixel(0x120A20)
    var skirtingLit = Pixel(0x34245A)
    var floor = [Pixel(0x120B22), Pixel(0x191030), Pixel(0x21163D)]
    var plank = Pixel(0x0B0716)
    var frame = Pixel(0x2C1D4D)
    var frameLit = Pixel(0x4E3784)
    var frameDark = Pixel(0x170E2B)
    var curtain = Pixel(0x4B1F6B)
    var curtainLit = Pixel(0x74389C)
    var curtainDark = Pixel(0x2A103D)
    var rod = Pixel(0x8A6FD0)
    var wood = Pixel(0x2A1A40)
    var woodLit = Pixel(0x4B3480)
    var woodDark = Pixel(0x170F28)
    var sheet = Pixel(0x9D8FD9)
    var sheetLit = Pixel(0xC9BEF2)
    var blanket = Pixel(0x5B2F9A)
    var blanketLit = Pixel(0x7D4BC4)
    var blanketDark = Pixel(0x3D1F6B)
    var pillow = Pixel(0xE4DCFA)
    var pillowShade = Pixel(0xB3A6DF)
    var desk = Pixel(0x3E2A5E)
    var deskLit = Pixel(0x6A4F9A)
    var deskFace = Pixel(0x261A3E)
    var plastic = Pixel(0xBBB2DA)
    var plasticShade = Pixel(0x8A80B0)
    var plasticDark = Pixel(0x5E557F)
    var screen = Pixel(0x08202E)
    var cyan = Pixel(0x5EF2FF)
    var cyanDim = Pixel(0x2A8FA0)
    var pink = Pixel(0xFF5FC8)
    var magenta = Pixel(0xD23CFF)
    var lilac = Pixel(0xB79CFF)
    var yellow = Pixel(0xFFE36E)
    var white = Pixel(0xF7F0FF)
    var box = Pixel(0x3D3A52)
    var boxLit = Pixel(0x6A6688)
    var boxDark = Pixel(0x24212F)
    var speaker = Pixel(0x15121F)
    var speakerRing = Pixel(0x8D88B0)
    var leaf = Pixel(0x2F6B6A)
    var leafLit = Pixel(0x4FA39A)
    var leafDark = Pixel(0x1E4A4F)
    var pot = Pixel(0xA0496E)
    var potLit = Pixel(0xC8659A)
    var rug = Pixel(0x4A1E5E)
    var rugPattern = Pixel(0x6E2A82)
    var rugEdge = Pixel(0xC24BB0)
    var chair = Pixel(0x6E2A82)
    var chairLit = Pixel(0xA0409F)
    var chairDark = Pixel(0x3B1748)
    var shadow = Pixel(0x0A0314)
    var splitPink = Pixel(0xFF3FD0)
    var splitCyan = Pixel(0x38F0FF)
    var label = Pixel(0xB02FC9)
    var labelLit = Pixel(0xD86AF0)
    var labelDark = Pixel(0x7A1F8E)
}

/* Looks for the room. The first is the one it was made with, lit by soft
   stippled glows; the rest are drawn the way pixel art is drawn by hand:
   flat colours, a pattern where there is one, and light as hard-edged
   shapes rather than haze. */
enum RoomStyle: Int, CaseIterable, Identifiable {
    case glow, flat, stars, brick, washitsu, collage, moonlit, sunset, handheld, memphis, neon, daylight

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .glow: "Midnight glow"
        case .flat: "Flat midnight"
        case .stars: "Star wallpaper"
        case .brick: "Brick loft"
        case .washitsu: "Japanese room"
        case .collage: "Poster wall"
        case .moonlit: "Moonlight"
        case .sunset: "Golden hour"
        case .handheld: "Four tones"
        case .memphis: "Memphis pop"
        case .neon: "Neon outline"
        case .daylight: "Daylight"
        }
    }

    var glows: Bool { self == .glow }

    /// The lamp's light, a hard-edged cone on the wall; none where it would be lost.
    var lampTint: Pixel? {
        switch self {
        case .glow, .daylight, .neon: nil
        case .washitsu, .sunset: Pixel(0xFFC680)
        case .moonlit: Pixel(0x8FA8FF)
        default: Pixel(0xFF5FC8)
        }
    }

    var palette: RoomPalette {
        var p = RoomPalette()
        switch self {
        case .glow:
            break
        case .flat, .handheld, .neon:
            p.wall = [Pixel(0x1B1133), Pixel(0x140C27), Pixel(0x0F081E), Pixel(0x2E2052)]
            p.floor = [Pixel(0x1A1030), Pixel(0x1E1338), Pixel(0x161029)]
            p.plank = Pixel(0x0D0818)
        case .stars:
            p.wall = [Pixel(0x221640), Pixel(0x3A2A6A), Pixel(0x2C1E52), Pixel(0x170E2D)]
            p.floor = [Pixel(0x2A1B47), Pixel(0x33225A), Pixel(0x211538)]
            p.rug = Pixel(0x5A1F4E); p.rugPattern = Pixel(0x7A2D68); p.rugEdge = Pixel(0xE07AB8)
        case .brick:
            p.wall = [Pixel(0x170C1F), Pixel(0x3A1C3E), Pixel(0x43213F), Pixel(0x331834), Pixel(0x4C2647), Pixel(0x5E3157)]
            p.floor = [Pixel(0x24202F), Pixel(0x2B2637), Pixel(0x18151F)]
            p.skirting = Pixel(0x18151F); p.skirtingLit = Pixel(0x2B2637)
            p.rug = Pixel(0x23343F); p.rugPattern = Pixel(0x2F4652); p.rugEdge = Pixel(0x4FA39A)
        case .washitsu:
            p.wall = [Pixel(0x41354A), Pixel(0x3A2F42), Pixel(0x26170F), Pixel(0x43291B)]
            p.floor = [Pixel(0x5A6340), Pixel(0x646E48), Pixel(0x1E2418), Pixel(0x4E5737)]
            p.skirting = Pixel(0x26170F); p.skirtingLit = Pixel(0x43291B)
            p.wood = Pixel(0x3A2418); p.woodLit = Pixel(0x5A3A26); p.woodDark = Pixel(0x24160F)
            p.desk = Pixel(0x4A2E20); p.deskLit = Pixel(0x6E4A33); p.deskFace = Pixel(0x2F1C13)
            p.frame = Pixel(0x3A2418); p.frameLit = Pixel(0x5A3A26); p.frameDark = Pixel(0x24160F)
            p.curtain = Pixel(0x2B2F5C); p.curtainLit = Pixel(0x3F4580); p.curtainDark = Pixel(0x1A1D3D); p.rod = Pixel(0x5A3A26)
            p.rug = Pixel(0x7A2A35); p.rugPattern = Pixel(0x8F3A44); p.rugEdge = Pixel(0xC2585E)
            p.blanket = Pixel(0x2F4A7A); p.blanketLit = Pixel(0x4566A0); p.blanketDark = Pixel(0x1F3358)
            p.sheet = Pixel(0xE2D6C0); p.sheetLit = Pixel(0xF4ECDD)
            p.chair = Pixel(0x7A2A35); p.chairLit = Pixel(0x9A4048); p.chairDark = Pixel(0x4A1820)
        case .collage:
            p.wall = [Pixel(0x1A1230)]
            p.floor = [Pixel(0x1A1030), Pixel(0x1E1338), Pixel(0x161029)]
            p.plank = Pixel(0x0D0818)
        case .moonlit:
            p.wall = [Pixel(0x111B36), Pixel(0x0D152C), Pixel(0x0A1124), Pixel(0x1B2A50)]
            p.floor = [Pixel(0x0F172C), Pixel(0x121B33), Pixel(0x2A4072)]
            p.plank = Pixel(0x0A1020)
            p.skirting = Pixel(0x0C1328); p.skirtingLit = Pixel(0x1F2C50)
            p.wood = Pixel(0x1A2340); p.woodLit = Pixel(0x2C3A66); p.woodDark = Pixel(0x0F1529)
            p.desk = Pixel(0x22305A); p.deskLit = Pixel(0x3A4C80); p.deskFace = Pixel(0x162042)
            p.frame = Pixel(0x1F2B4E); p.frameLit = Pixel(0x34467A); p.frameDark = Pixel(0x111A33)
            p.curtain = Pixel(0x23305E); p.curtainLit = Pixel(0x34467F); p.curtainDark = Pixel(0x151D3B)
            p.rug = Pixel(0x1E2A52); p.rugPattern = Pixel(0x2A3A6E); p.rugEdge = Pixel(0x5A7BC8)
            p.blanket = Pixel(0x2A3F78); p.blanketLit = Pixel(0x3D5899); p.blanketDark = Pixel(0x1C2B55)
            p.chair = Pixel(0x2A3F78); p.chairLit = Pixel(0x3D5899); p.chairDark = Pixel(0x1C2B55)
        case .sunset:
            p.wall = [Pixel(0x6E3446), Pixel(0x5A2A3C), Pixel(0x8E4C58), Pixel(0x7A3D4D)]
            p.floor = [Pixel(0x4A2A2E), Pixel(0x523031), Pixel(0x7E4840)]
            p.plank = Pixel(0x351D22)
            p.skirting = Pixel(0x3A1D24); p.skirtingLit = Pixel(0x8A4A50)
            p.wood = Pixel(0x5A3028); p.woodLit = Pixel(0x7E4636); p.woodDark = Pixel(0x3A1D1A)
            p.desk = Pixel(0x6A3A30); p.deskLit = Pixel(0x8E5240); p.deskFace = Pixel(0x4A2620)
            p.frame = Pixel(0x5A3028); p.frameLit = Pixel(0x7E4636); p.frameDark = Pixel(0x3A1D1A)
            p.curtain = Pixel(0xC9705F); p.curtainLit = Pixel(0xE58E74); p.curtainDark = Pixel(0x9A4E48); p.rod = Pixel(0xE5B07A)
            p.rug = Pixel(0x8E3E4A); p.rugPattern = Pixel(0xA8505A); p.rugEdge = Pixel(0xE8907A)
            p.blanket = Pixel(0xD07A5E); p.blanketLit = Pixel(0xEC9A74); p.blanketDark = Pixel(0xA45A48)
            p.sheet = Pixel(0xF0C9B0); p.sheetLit = Pixel(0xFFE2CC)
            p.chair = Pixel(0x8E3E4A); p.chairLit = Pixel(0xA8505A); p.chairDark = Pixel(0x5E2430)
        case .memphis:
            p.wall = [Pixel(0x2B1D59)]
            p.floor = [Pixel(0x2E2050), Pixel(0x17102E)]
            p.rug = Pixel(0x1F6F78); p.rugPattern = Pixel(0x2A8E96); p.rugEdge = Pixel(0xFFE36E)
        case .daylight:
            p.wall = [Pixel(0xCFC3EE), Pixel(0xB9AAE0), Pixel(0xA898D4), Pixel(0xE2DAF8)]
            p.floor = [Pixel(0xA07A64), Pixel(0xAE8670), Pixel(0x8A6754)]
            p.plank = Pixel(0x6E5040)
            p.skirting = Pixel(0xE8E0F8); p.skirtingLit = Pixel(0xFFFFFF)
            p.wood = Pixel(0x8A6754); p.woodLit = Pixel(0xB08A70); p.woodDark = Pixel(0x5E4436)
            p.desk = Pixel(0xC9A88C); p.deskLit = Pixel(0xE2C6AA); p.deskFace = Pixel(0x9E7E66)
            p.frame = Pixel(0xF0EAF8); p.frameLit = Pixel(0xFFFFFF); p.frameDark = Pixel(0xC0B4DC)
            p.curtain = Pixel(0xF2A6C8); p.curtainLit = Pixel(0xFFC6DE); p.curtainDark = Pixel(0xD07FA6)
            p.rug = Pixel(0x8FB8F0); p.rugPattern = Pixel(0xA9CBF6); p.rugEdge = Pixel(0xF08FB8)
            p.blanket = Pixel(0x9AA8F0); p.blanketLit = Pixel(0xB8C3F8); p.blanketDark = Pixel(0x7A86D0)
            p.chair = Pixel(0xF08FB8); p.chairLit = Pixel(0xFFB0D0); p.chairDark = Pixel(0xC0688F)
        }
        return p
    }
}

// MARK: - Walls and floors

extension RoomPainter {
    func paintStyleWalls(_ c: inout RoomCanvas, ambient: Double) {
        switch style {
        case .glow: break
        case .flat, .handheld, .neon, .daylight: panelledWall(&c); boards(&c)
        case .stars: starWallpaper(&c); carpet(&c)
        case .brick: brickWall(&c); concrete(&c)
        case .washitsu: washitsuWall(&c); tatami(&c)
        case .collage: c.fill(0, 0, layout.width, layout.floorY, C.wall[0]); posterCollage(&c); boards(&c)
        case .moonlit: panelledWall(&c); boards(&c); moonlight(&c)
        case .sunset: panelledWall(&c); boards(&c); sunbeams(&c)
        case .memphis: memphisWall(&c); checkerFloor(&c)
        }
        c.fill(0, layout.floorY - 2, layout.width, 2, C.skirting)
        c.fill(0, layout.floorY - 3, layout.width, 1, C.skirtingLit)
        if let tint = style.lampTint { lampCone(&c, tint) }
    }

    private func outline(_ c: inout RoomCanvas, _ r: IRect, _ color: Pixel) {
        c.fill(r.x, r.y, r.w, 1, color)
        c.fill(r.x, r.maxY - 1, r.w, 1, color)
        c.fill(r.x, r.y, 1, r.h, color)
        c.fill(r.maxX - 1, r.y, 1, r.h, color)
    }

    /// Two flat tones: paint above a rail, panels below it.
    private func panelledWall(_ c: inout RoomCanvas) {
        let L = layout, rail = L.floorY * 62 / 100
        c.fill(0, 0, L.width, rail, C.wall[0])
        c.fill(0, rail, L.width, L.floorY - rail, C.wall[1])
        c.fill(0, 0, L.width, 2, C.wall[2])
        var x = 5
        while x < L.width - 12 {
            outline(&c, IRect(x: x, y: rail + 5, w: 20, h: L.floorY - rail - 10), C.wall[2])
            x += 26
        }
        c.fill(0, rail - 1, L.width, 2, C.wall[3])
        c.fill(0, rail - 1, L.width, 1, C.wall[3].mixed(C.white, 0.18))
    }

    /// Floorboards, each row a little deeper than the one behind it.
    private func boards(_ c: inout RoomCanvas) {
        let L = layout
        var y = L.floorY, row = 0
        while y < L.height {
            let depth = 4 + row
            let tone = C.floor[row % 2 == 0 ? 0 : 1]
            for yy in y..<min(L.height, y + depth) {
                for x in 0..<L.width {
                    let joint = (x + row * 29) % 53 == 0
                    c[x, yy] = yy == y + depth - 1 || joint ? C.plank : tone
                }
            }
            y += depth
            row += 1
        }
    }

    private func starWallpaper(_ c: inout RoomCanvas) {
        let L = layout
        c.fill(0, 0, L.width, L.floorY, C.wall[0])
        for gy in 0..<(L.floorY / 9 + 1) {
            for gx in 0..<(L.width / 10 + 2) {
                let x = gx * 10 + (gy % 2) * 5, y = gy * 9 + 4
                c[x, y] = C.wall[1]; c[x - 1, y] = C.wall[1]; c[x + 1, y] = C.wall[1]
                c[x, y - 1] = C.wall[1]; c[x, y + 1] = C.wall[1]
                c[x + 5, y + 4] = C.wall[2]
            }
        }
        c.fill(0, 0, L.width, 3, C.wall[3])
        c.fill(0, 3, L.width, 1, C.wall[1])
    }

    private func carpet(_ c: inout RoomCanvas) {
        let L = layout
        c.fill(0, L.floorY, L.width, L.height - L.floorY, C.floor[0])
        for y in stride(from: L.floorY + 2, to: L.height, by: 4) {
            for x in stride(from: (y / 4) % 2 * 3, to: L.width, by: 6) { c[x, y] = C.floor[1] }
        }
    }

    private func brickWall(_ c: inout RoomCanvas) {
        let L = layout
        c.fill(0, 0, L.width, L.floorY, C.wall[0])
        var row = 0
        for y in stride(from: 0, to: L.floorY, by: 5) {
            let offset = row % 2 == 0 ? 0 : -5
            var col = 0
            for x in stride(from: offset, to: L.width, by: 11) {
                let n = roomNoise(row * 131 + col * 17)
                let tone = C.wall[1 + Int(n * 4) % 4]
                c.fill(x, y, 10, 4, tone)
                if roomNoise(row * 7 + col * 43) > 0.55 { c.fill(x, y, 10, 1, C.wall[5]) }
                if roomNoise(row * 19 + col * 3) > 0.85 { c[x + 9, y + 3] = C.wall[0] }
                col += 1
            }
            row += 1
        }
    }

    private func concrete(_ c: inout RoomCanvas) {
        let L = layout
        c.fill(0, L.floorY, L.width, L.height - L.floorY, C.floor[0])
        c.fill(0, L.floorY + 16, L.width, 1, C.floor[2])
        for x in stride(from: 37, to: L.width, by: 61) { c.fill(x, L.floorY + 17, 1, L.height - L.floorY - 17, C.floor[2]) }
        // a few cracks
        for k in 0..<4 {
            var x = Int(roomNoise(k * 11) * Double(L.width)), y = L.floorY + 20 + Int(roomNoise(k * 5) * 20)
            for _ in 0..<12 {
                c[x, y] = C.floor[2]
                x += 1
                y += roomNoise(x * 3 + k) > 0.5 ? 1 : 0
            }
        }
        for y in L.floorY..<L.height { for x in 0..<L.width where roomNoise(x * 7 + y * 131) > 0.985 { c[x, y] = C.floor[1] } }
    }

    private func washitsuWall(_ c: inout RoomCanvas) {
        let L = layout
        c.fill(0, 0, L.width, L.floorY, C.wall[0])
        c.fill(0, L.floorY - 9, L.width, 7, C.wall[1])
        let beam = L.floorY * 16 / 100
        c.fill(0, beam, L.width, 3, C.wall[2])
        c.fill(0, beam, L.width, 1, C.wall[3])
        c.fill(0, 0, L.width, 2, C.wall[2])
        for x in [0, L.width - 4] {
            c.fill(x, 0, 4, L.floorY, C.wall[2])
            c.fill(x, 0, 1, L.floorY, C.wall[3])
        }
    }

    private func tatami(_ c: inout RoomCanvas) {
        let L = layout
        var y = L.floorY, row = 0
        while y < L.height {
            let depth = 8 + row * 2
            let long = 44, short = 22
            var x = row % 2 == 0 ? 0 : -short
            var k = 0
            while x < L.width {
                let w = (k + row) % 3 == 0 ? short : long
                for yy in y..<min(L.height, y + depth) {
                    for xx in max(0, x)..<min(L.width, x + w) {
                        c[xx, yy] = (yy - y) % 2 == 0 ? C.floor[0] : C.floor[1]
                    }
                }
                c.fill(x, y, w, 2, C.floor[2])
                c.fill(x, y, 1, depth, C.floor[3])
                x += w
                k += 1
            }
            y += depth
            row += 1
        }
    }

    /// Flyers, photos and stickers over the wall, kept off the window, the clock and the desk.
    private func posterCollage(_ c: inout RoomCanvas) {
        let L = layout
        let keepOff = [
            IRect(x: L.window.x - 14, y: L.window.y - 10, w: L.window.w + 28, h: L.window.h + 26),
            IRect(x: L.clock.x - 5, y: L.clock.y - 5, w: L.clock.w + 10, h: L.clock.h + 34),
            IRect(x: L.width - RoomLayout.popupReach, y: 0, w: RoomLayout.popupReach, h: 74),
            IRect(x: L.desk.x - 18, y: L.shelfY - 12, w: L.desk.w + 22, h: L.floorY),
            IRect(x: L.poster.x - 2, y: L.poster.y - 3, w: L.poster.w + 4, h: L.poster.h + 5),
            IRect(x: 0, y: L.bed.y - 18, w: L.bed.maxX, h: 30),
        ]
        let schemes: [(Pixel, Pixel)] = [
            (Pixel(0xFF5FC8), Pixel(0x2B1A4F)), (Pixel(0x5EF2FF), Pixel(0x1B2440)), (Pixel(0xFFE36E), Pixel(0x3A1D4F)),
            (Pixel(0xB79CFF), Pixel(0x22163F)), (Pixel(0xF7F0FF), Pixel(0xD23CFF)), (Pixel(0x2B1A4F), Pixel(0xFF8FD6)),
        ]
        var i = 0
        for gy in stride(from: 3, to: L.floorY - 14, by: 15) {
            for gx in stride(from: 1, to: L.width - 8, by: 13) {
                i += 1
                let w = 9 + Int(roomNoise(i * 3) * 8), h = 11 + Int(roomNoise(i * 5) * 8)
                let x = gx + Int(roomNoise(i * 7) * 4), y = gy + Int(roomNoise(i * 11) * 4)
                let r = IRect(x: x, y: y, w: w, h: h)
                guard roomNoise(i * 13) > 0.12,
                      !keepOff.contains(where: { $0.x < r.maxX && r.x < $0.maxX && $0.y < r.maxY && r.y < $0.maxY })
                else { continue }
                let (fg, bg) = schemes[Int(roomNoise(i * 17) * Double(schemes.count)) % schemes.count]
                c.fill(r.x - 1, r.y - 1, r.w + 2, r.h + 2, C.ink)
                c.fill(r, bg)
                switch Int(roomNoise(i * 19) * 5) {
                case 0:
                    for yy in 0..<r.h { for xx in 0..<r.w {
                        let dx = xx - r.w / 2, dy = yy - r.h / 3
                        if dx * dx + dy * dy <= (r.w / 3) * (r.w / 3) { c[r.x + xx, r.y + yy] = fg }
                    } }
                case 1:
                    for yy in stride(from: 2, to: r.h - 1, by: 3) { c.fill(r.x + 1, r.y + yy, r.w - 2, 1, fg) }
                case 2:
                    // a photo: white border round a little scene
                    c.fill(r, C.white)
                    c.fill(r.x + 1, r.y + 1, r.w - 2, r.h - 5, bg)
                    c.fill(r.x + 2, r.y + r.h - 9, r.w - 4, 3, fg)
                case 3:
                    for yy in 0..<(r.h * 2 / 3) { c.fill(r.x + r.w / 2 - yy / 2, r.y + 2 + yy, yy + 1, 1, fg) }
                default:
                    c.fill(r.x + 2, r.y + 2, r.w - 4, 4, fg)
                    for yy in stride(from: 8, to: r.h - 1, by: 2) { c.fill(r.x + 2, r.y + yy, Int(Double(r.w - 4) * (0.4 + roomNoise(i + yy) * 0.6)), 1, fg) }
                }
                c.fill(r.x + r.w / 2 - 1, r.y - 2, 3, 1, Pixel(0xD8D0EE))
            }
        }
        // stickers in what is left
        for gy in stride(from: 6, to: L.floorY - 8, by: 9) {
            for gx in stride(from: 4, to: L.width - 4, by: 9) {
                i += 1
                let x = gx + Int(roomNoise(i * 3) * 4), y = gy + Int(roomNoise(i * 7) * 4)
                guard roomNoise(i * 23) > 0.7, c[x, y] == C.wall[0], c[x + 4, y + 4] == C.wall[0],
                      !keepOff.contains(where: { $0.contains(x, y) || $0.contains(x + 4, y + 4) })
                else { continue }
                let col = schemes[Int(roomNoise(i * 29) * Double(schemes.count)) % schemes.count].0
                if roomNoise(i * 31) > 0.5 {
                    c.fill(x + 1, y, 1, 1, col); c.fill(x + 3, y, 1, 1, col); c.fill(x, y + 1, 5, 2, col); c.fill(x + 1, y + 3, 3, 1, col); c[x + 2, y + 4] = col
                } else {
                    c.fill(x + 1, y, 3, 5, col); c.fill(x, y + 1, 5, 3, col)
                }
            }
        }
    }

    /// The window's shape laid on the floor by the moon, hard-edged.
    private func moonlight(_ c: inout RoomCanvas) {
        let L = layout, w = L.window
        // on the floor in front of the bed, thrown long by a low moon
        let top = L.bed.maxY + 1, depth = 22
        for y in top..<min(L.height, top + depth) {
            let t = y - top
            let x0 = w.x + 24 + t * 2, x1 = w.maxX + 24 + t * 2
            let mullion = w.x + 24 + w.w / 2 + t * 2
            for x in x0..<x1 where abs(x - mullion) > 0 && t != depth * 45 / 100 { c[x, y] = C.floor[2] }
        }
    }

    /// Low sun through the window: long hard-edged beams down the wall and over the floor.
    private func sunbeams(_ c: inout RoomCanvas) {
        let L = layout, w = L.window
        for (start, width) in [(0, 9), (12, 5), (20, 7)] {
            for y in (w.y + start / 2)..<min(L.height, L.floorY + 26) {
                let x0 = w.maxX - 6 + start + (y - w.y) * 3 / 2
                let tone = y < L.floorY ? C.wall[2] : C.floor[2]
                for x in x0..<(x0 + width) where x > w.maxX + 2 || y > w.maxY + 3 { c[x, y] = tone }
            }
        }
    }

    private func memphisWall(_ c: inout RoomCanvas) {
        let L = layout
        c.fill(0, 0, L.width, L.floorY, C.wall[0])
        let keepOff = IRect(x: L.clock.x - 8, y: L.clock.y - 8, w: L.clock.w + 16, h: L.clock.h + 44)
        var i = 0
        for gy in stride(from: 6, to: L.floorY - 10, by: 16) {
            for gx in stride(from: 4, to: L.width - 6, by: 18) {
                i += 1
                let x = gx + Int(roomNoise(i * 3) * 8), y = gy + Int(roomNoise(i * 7) * 6)
                guard !keepOff.contains(x, y), !keepOff.contains(x + 8, y + 5) else { continue }
                switch Int(roomNoise(i * 11) * 4) {
                case 0:
                    for k in 0..<9 { c[x + k, y + (k / 2) % 2 * 2] = C.pink; c[x + k, y + (k / 2) % 2 * 2 + 1] = C.pink }
                case 1:
                    for k in 0..<5 { c[x + k, y + 4] = C.cyan; c[x + k / 2, y + 4 - k] = C.cyan; c[x + 4 - k / 2, y + 4 - k] = C.cyan }
                case 2:
                    c.fill(x, y, 2, 2, C.yellow); c.fill(x + 4, y + 2, 2, 2, C.yellow); c.fill(x + 1, y + 5, 2, 2, C.yellow)
                default:
                    c.fill(x + 2, y, 1, 5, C.lilac); c.fill(x, y + 2, 5, 1, C.lilac)
                }
            }
        }
    }

    private func checkerFloor(_ c: inout RoomCanvas) {
        let L = layout
        for y in L.floorY..<L.height {
            let row = (y - L.floorY) / 5
            for x in 0..<L.width { c[x, y] = ((x / 8) + row) % 2 == 0 ? C.floor[0] : C.floor[1] }
        }
    }

    /// The lamp's light: a hard-edged cone down the wall to the desk.
    private func lampCone(_ c: inout RoomCanvas, _ tint: Pixel) {
        let l = layout.lamp, d = layout.desk
        let top = l.y + 6, bottom = d.y - 1
        guard bottom > top else { return }
        for y in top...bottom {
            let half = 3 + (y - top) * 12 / max(1, bottom - top)
            for x in (l.midX - half)...(l.midX + half) { c.blend(x, y, tint, 0.16) }
        }
    }

    // MARK: Over the whole room

    /// Everything but its edges black, and the edges lit up: line art in neon.
    func neonEdges(_ c: inout RoomCanvas) {
        let src = c
        func lum(_ p: Pixel) -> Double { (0.3 * Double(p.r) + 0.59 * Double(p.g) + 0.11 * Double(p.b)) / 255 }
        for y in 0..<c.height {
            for x in 0..<c.width {
                let p = src[x, y], l = lum(p)
                var edge = false
                for (dx, dy) in [(1, 0), (0, 1), (-1, 0), (0, -1)] where src.contains(x + dx, y + dy) {
                    if abs(lum(src[x + dx, y + dy]) - l) > 0.05 { edge = true; break }
                }
                if edge {
                    let peak = Double(max(p.r, p.g, p.b, 1))
                    let k = min(3.5, 235 / peak)
                    c[x, y] = Pixel(r: UInt8(min(255, Double(p.r) * k)), g: UInt8(min(255, Double(p.g) * k)), b: UInt8(min(255, Double(p.b) * k)))
                } else {
                    c[x, y] = Pixel(0x06040C)
                }
            }
        }
    }

    /// Every colour to one of four purples, as an old handheld's screen.
    func fourTones(_ c: inout RoomCanvas) {
        let tones = [Pixel(0x150C26), Pixel(0x4A2B7C), Pixel(0x9D72DB), Pixel(0xEDE3FF)]
        for i in c.pixels.indices {
            let p = c.pixels[i]
            let l = (0.3 * Double(p.r) + 0.59 * Double(p.g) + 0.11 * Double(p.b)) / 255
            c.pixels[i] = tones[l < 0.13 ? 0 : l < 0.32 ? 1 : l < 0.6 ? 2 : 3]
        }
    }
}
