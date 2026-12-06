import Foundation

/* The room, painted. Everything that holds still — the wall and its glow,
   the floor, the furniture — is painted once and kept; each frame starts
   from that and lays over it what moves: the weather in the window, the
   monitor, the fairy lights, the boombox, the clock, and everyone in the
   room. At night the whole frame is turned to dim reds, as StandBy does. */
@MainActor
struct RoomPainter {
    let layout: RoomLayout

    /// The still part of the room as last painted, and for what.
    private static var backdrop: (key: String, canvas: RoomCanvas)?

    let style: RoomStyle
    let face: ClockFace
    /// The style's colours.
    let C: RoomPalette

    init(layout: RoomLayout, style: RoomStyle = .glow, face: ClockFace = .glitch) {
        self.layout = layout
        self.style = style
        self.face = face
        C = style.palette
    }

    // MARK: A frame

    func paint(_ world: RoomWorld, _ inputs: RoomInputs, time: Double) -> RoomCanvas {
        let ambient: Double
        switch inputs.sky.phase {
        case .day: ambient = 1
        case .twilight: ambient = 0.5
        case .night: ambient = 0
        }
        let key = "\(style) \(layout.width)x\(layout.height) \(ambient)"
        var c: RoomCanvas
        if let kept = Self.backdrop, kept.key == key {
            c = kept.canvas
        } else {
            c = RoomCanvas(width: layout.width, height: layout.height)
            paintBackdrop(&c, ambient: ambient)
            Self.backdrop = (key, c)
        }
        let still = inputs.reduceMotion
        let t = still ? 0 : time

        paintWindow(&c, inputs, world, time: t)
        paintMonitor(&c, inputs, time: t)
        paintLamp(&c, time: t)
        paintLights(&c, time: t)
        paintBoombox(&c, music: inputs.music, time: t)
        if face == .glitch { paintClock(&c, inputs.clock, time: time, still: still) } else { paintFace(&c, face, clock: inputs.clock, time: time) }
        let below = paintLabel(&c, inputs.date, x: layout.clockX, y: layout.clock.maxY + 5, label: true, color: C.white)
        _ = paintLabel(&c, inputs.weather, x: layout.clockX, y: below + 4, label: false, color: C.white)
        paintBed(&c, world, time: t)
        paintPeople(&c, world, time: t)
        paintEffects(&c, world, time: time)
        if style == .handheld { fourTones(&c) }
        if inputs.night { redden(&c) }
        return c
    }

    // MARK: The still room

    private func paintBackdrop(_ c: inout RoomCanvas, ambient: Double) {
        if style == .glow { paintGlowWalls(&c, ambient: ambient) } else { paintStyleWalls(&c, ambient: ambient) }
        paintFurniture(&c)
        if style == .neon { neonEdges(&c) }
    }

    /// The first room's wall and floor: lit by soft stippled glows.
    private func paintGlowWalls(_ c: inout RoomCanvas, ambient: Double) {
        let L = layout, W = L.width, H = L.height
        // the wall, darkest up by the ceiling, with a faint stripe in the paper
        for y in 0..<L.floorY {
            let t = Double(y) / Double(L.floorY) * 0.85 + ambient * 0.15
            for x in 0..<W {
                c[x, y] = x % 9 == 4 && Dither.threshold(x, y) < 0.35 ? C.wallStripe : Dither.ramp(C.wall, t, x, y)
            }
        }
        // light on the wall: the monitor's, the lamp's, the window's, and the clock's own
        glow(&c, x: L.crt.midX, y: L.crt.midY, radius: 46, color: C.cyan, strength: 0.32, below: L.floorY)
        glow(&c, x: L.lamp.midX, y: L.lamp.y + 4, radius: 34, color: C.pink, strength: 0.38, below: L.floorY)
        glow(&c, x: L.window.midX, y: L.window.midY, radius: Double(L.window.w) * 0.95,
             color: ambient > 0.5 ? Pixel(0xB9C8FF) : Pixel(0x7B6BD8), strength: 0.18 + ambient * 0.16, below: L.floorY)
        glow(&c, x: L.clock.midX, y: L.clock.midY, radius: Double(L.clock.w) * 0.75, color: C.magenta, strength: 0.22, below: L.floorY)

        // the skirting board
        c.fill(0, L.floorY - 2, W, 2, C.skirting)
        c.fill(0, L.floorY - 3, W, 1, C.skirtingLit)

        // the floor: boards, lighter towards the front
        for y in L.floorY..<H {
            let t = Double(y - L.floorY) / Double(max(1, H - L.floorY)) * 0.8 + ambient * 0.2
            for x in 0..<W {
                let row = (y - L.floorY) / 6
                let joint = (x + row * 23) % 47 == 0
                c[x, y] = (y - L.floorY) % 6 == 5 || joint ? C.plank : Dither.ramp(C.floor, t, x, y)
            }
        }
        glow(&c, x: L.crt.midX, y: L.floorY + 8, radius: 40, color: C.cyan, strength: 0.14, below: H)
        glow(&c, x: L.lamp.midX, y: L.floorY + 8, radius: 34, color: C.pink, strength: 0.14, below: H)
        // the window's light on the floor
        for y in (L.floorY + 4)..<min(H, L.floorY + 22) {
            let skew = (y - L.floorY) / 2
            for x in (L.window.x + 8 + skew)..<(L.window.maxX + skew) where Dither.threshold(x, y) < 0.22 + ambient * 0.2 {
                c.blend(x, y, Pixel(0x8A7FE0), 0.35)
            }
        }
    }

    private func paintFurniture(_ c: inout RoomCanvas) {
        let L = layout, W = L.width
        paintRug(&c)
        paintWindowFrame(&c)
        paintPoster(&c)
        paintBedFrame(&c)
        paintShelf(&c)
        paintDesk(&c)
        if let plant = L.plant { paintPlant(&c, plant) }
        paintBoomboxBody(&c)
        paintChair(&c)
        // the fairy lights' wire, sagging across the top of the wall
        for x in 2..<(W - 2) { c[x, lightsY(x)] = C.woodDark }
    }

    /// Light from a lamp, stippled in quarter steps so it stays pixel art.
    private func glow(_ c: inout RoomCanvas, x cx: Int, y cy: Int, radius r: Double, color: Pixel, strength: Double, below limit: Int) {
        let reach = Int(r)
        let y0 = max(0, cy - reach), y1 = min(limit - 1, cy + reach)
        let x0 = max(0, cx - reach), x1 = min(c.width - 1, cx + reach)
        guard y0 <= y1, x0 <= x1 else { return }
        for y in y0...y1 {
            for x in x0...x1 {
                let dx = Double(x - cx), dy = Double(y - cy) * 1.25
                let d = (dx * dx + dy * dy).squareRoot() / r
                guard d < 1 else { continue }
                let f = (1 - d) * (1 - d) * strength * 4
                let level = f.rounded(.down) + (f - f.rounded(.down) > Dither.threshold(x, y) ? 1 : 0)
                if level > 0 { c.blend(x, y, color, min(0.7, level / 4)) }
            }
        }
    }

    private func paintRug(_ c: inout RoomCanvas) {
        let r = layout.rug
        let cx = Double(r.midX), cy = Double(r.midY), rx = Double(r.w) / 2, ry = Double(r.h) / 2
        for y in r.y..<r.maxY {
            for x in (r.x - 3)..<(r.maxX + 3) {
                let dx = (Double(x) - cx) / rx, dy = (Double(y) - cy) / ry
                let d = dx * dx + dy * dy
                if d <= 1 {
                    let diamond = (abs(x - r.midX) + abs(y - r.midY) * 3) % 12
                    c[x, y] = d > 0.78 ? C.rugEdge : d > 0.66 ? C.rug : diamond < 2 ? C.rugPattern : C.rug
                } else if d <= 1.25, abs(dx) > 0.92, y % 2 == 0 {
                    c[x, y] = C.sheet  // the fringe at each end
                }
            }
        }
    }

    private func paintWindowFrame(_ c: inout RoomCanvas) {
        let w = layout.window
        c.fill(w.x - 3, w.y - 3, w.w + 6, w.h + 6, C.frame)
        c.fill(w.x - 3, w.y - 3, w.w + 6, 1, C.frameLit)
        c.fill(w.x - 3, w.y - 3, 1, w.h + 6, C.frameLit)
        c.fill(w.x - 1, w.y - 1, w.w + 2, w.h + 2, C.frameDark)
        // the sill
        c.fill(w.x - 6, w.maxY + 3, w.w + 12, 3, C.frame)
        c.fill(w.x - 6, w.maxY + 3, w.w + 12, 1, C.frameLit)
        c.fill(w.x - 5, w.maxY + 6, w.w + 10, 1, C.ink)
        // a little cactus on the sill
        let px = w.maxX - 8
        c.fill(px, w.maxY, 4, 3, C.pot)
        c.fill(px + 1, w.maxY - 4, 2, 4, C.leafLit)
        c[px, w.maxY - 3] = C.leaf
        c[px + 3, w.maxY - 2] = C.leaf
        // the rod and the curtains, gathered back either side
        c.fill(w.x - 11, w.y - 7, w.w + 22, 2, C.rod)
        c.fill(w.x - 12, w.y - 8, 2, 4, C.lilac)
        c.fill(w.maxX + 10, w.y - 8, 2, 4, C.lilac)
        for side in [-1, 1] {
            let x0 = side < 0 ? w.x - 10 : w.maxX - 5
            for x in x0..<(x0 + 15) {
                let fold = (x - x0) % 4
                let col = fold == 0 ? C.curtainLit : fold == 3 ? C.curtainDark : C.curtain
                let inner = side < 0 ? x - x0 : x0 + 14 - x
                // narrower at the tie, where the curtain is gathered
                let tie = w.y + w.h * 55 / 100
                let bottom = w.maxY + 12 + (x % 3 == 0 ? 1 : 0)
                for y in (w.y - 5)..<bottom {
                    let pinch = y > tie - 6 && y < tie + 8 ? 6 - abs(y - tie) / 2 : 0
                    if inner < 15 - max(0, pinch) { c[x, y] = col }
                }
            }
            let tx = side < 0 ? w.x - 6 : w.maxX + 1
            c.fill(tx, w.y + w.h * 55 / 100, 5, 2, C.pink)
        }
    }

    private func paintPoster(_ c: inout RoomCanvas) {
        let p = layout.poster
        c.fill(p.x - 1, p.y - 1, p.w + 2, p.h + 2, C.ink)
        c.fill(p, Pixel(0x1B0D2E))
        // a pink moon over cyan glitch lines and a block of tiny print
        for y in 0..<p.h { for x in 0..<p.w {
            let dx = Double(x - p.w / 2), dy = Double(y - 6)
            if dx * dx + dy * dy <= 12 { c[p.x + x, p.y + y] = (x + y) % 2 == 0 ? C.pink : Pixel(0xFF8FD6) }
        } }
        for (row, shift) in [(11, 2), (13, -1), (14, 3)] {
            c.fill(p.x + 1 + max(0, shift), p.y + row, p.w - 3, 1, C.cyan)
        }
        for row in [16, 17] { for x in stride(from: 2, to: p.w - 2, by: 2) where roomNoise(row * 31 + x) > 0.3 {
            c[p.x + x, p.y + row] = C.lilac
        } }
        c.fill(p.x - 1, p.y - 2, 3, 1, Pixel(0xD8D0EE))
        c.fill(p.maxX - 2, p.y - 2, 3, 1, Pixel(0xD8D0EE))
    }

    private func paintBedFrame(_ c: inout RoomCanvas) {
        let b = layout.bed
        // headboard
        c.fill(b.x, b.y - 14, 5, b.h + 14, C.wood)
        c.fill(b.x, b.y - 14, 5, 1, C.woodLit)
        c.fill(b.x + 4, b.y - 13, 1, b.h + 13, C.woodDark)
        // the frame's front, and its feet
        c.fill(b.x + 5, b.y + 5, b.w - 5, b.h - 8, C.wood)
        c.fill(b.x + 5, b.y + 5, b.w - 5, 1, C.woodLit)
        c.fill(b.x + 6, b.maxY - 3, 3, 3, C.woodDark)
        c.fill(b.maxX - 4, b.maxY - 3, 3, 3, C.woodDark)
        // the mattress
        c.fill(b.x + 5, b.y, b.w - 5, 5, C.sheet)
        c.fill(b.x + 5, b.y, b.w - 5, 1, C.sheetLit)
        // the pillow
        let p = layout.pillow
        c.fill(p.x + 1, p.y, p.w - 2, p.h, C.pillow)
        c.fill(p.x, p.y + 1, p.w, p.h - 2, C.pillow)
        c.fill(p.x + 1, p.maxY - 1, p.w - 2, 1, C.pillowShade)
        paintBlanket(&c, from: p.maxX - 2, top: b.y - 1)
    }

    /// The covers, from `x` to the foot of the bed, hanging over the front.
    private func paintBlanket(_ c: inout RoomCanvas, from x0: Int, top: Int) {
        let b = layout.bed
        for x in x0..<b.maxX {
            for y in top..<(b.y + 10) {
                let plaid = (x - x0) % 6 == 0 || (y - top) % 5 == 0
                c[x, y] = y == top ? C.blanketLit : plaid ? C.blanketDark : C.blanket
            }
            if (x - x0) % 3 == 0 { c[x, b.y + 10] = C.blanketDark }
        }
        c.fill(x0, top, 1, b.y + 10 - top, C.blanketLit)
    }

    private func paintShelf(_ c: inout RoomCanvas) {
        let d = layout.desk, y = layout.shelfY
        c.fill(d.x + 2, y, d.w - 4, 2, C.desk)
        c.fill(d.x + 2, y, d.w - 4, 1, C.deskLit)
        c.fill(d.x + 5, y + 2, 1, 3, C.deskFace)
        c.fill(d.maxX - 6, y + 2, 1, 3, C.deskFace)
        // books, and a jar of something glowing
        let colours = [C.pink, C.cyan, C.lilac, C.yellow, Pixel(0x7A5CFF), Pixel(0xFF8FD6)]
        var x = d.x + 4
        var i = 0
        while x < d.x + d.w * 55 / 100 {
            let w = 2 + Int(roomNoise(i * 7 + 3) * 2)
            let h = 5 + Int(roomNoise(i * 13 + 1) * 4)
            let col = colours[Int(roomNoise(i * 5 + 9) * Double(colours.count)) % colours.count]
            c.fill(x, y - h, w, h, col.mixed(C.ink, 0.35))
            c.fill(x, y - h, 1, h, col.mixed(C.ink, 0.15))
            x += w + (roomNoise(i * 3) > 0.8 ? 1 : 0)
            i += 1
        }
        let jar = d.x + d.w * 70 / 100
        c.fill(jar, y - 7, 5, 7, Pixel(0x3B2A6E))
        c.fill(jar + 1, y - 5, 3, 4, C.yellow)
        c.fill(jar, y - 8, 5, 1, C.lilac)
    }

    private func paintDesk(_ c: inout RoomCanvas) {
        let d = layout.desk, m = layout.crt, l = layout.lamp
        // top, front and legs
        c.fill(d.x, d.y, d.w, 3, C.desk)
        c.fill(d.x, d.y, d.w, 1, C.deskLit)
        c.fill(d.x + 1, d.y + 3, d.w - 2, 4, C.deskFace)
        c.fill(d.x + 2, d.y + 7, 3, d.h - 7, C.deskFace)
        c.fill(d.x + 2, d.y + 7, 1, d.h - 7, C.desk)
        // drawers
        let dx = d.maxX - 17
        c.fill(dx, d.y + 3, 15, d.h - 3, C.deskFace)
        c.fill(dx, d.y + 3, 1, d.h - 3, C.desk)
        for row in [d.y + 10, d.y + 18] {
            c.fill(dx + 1, row, 14, 1, C.woodDark)
            c.fill(dx + 6, row - 4, 3, 1, C.lilac)
        }
        // the monitor: a box of a thing, with a keyboard in front
        c.fill(m.x - 1, m.y - 1, m.w + 2, m.h + 1, C.ink)
        c.fill(m.x, m.y, m.w, m.h, C.plastic)
        c.fill(m.maxX - 3, m.y + 1, 3, m.h - 1, C.plasticShade)
        c.fill(m.x, m.maxY - 4, m.w, 4, C.plasticShade)
        c.fill(m.x, m.y, m.w, 1, C.white)
        c.fill(m.x + 3, m.y + 3, m.w - 7, m.h - 10, C.plasticDark)
        c.fill(m.x + 4, m.maxY - 3, 2, 1, C.plasticDark)
        c.fill(m.x + 7, m.maxY - 3, 2, 1, C.plasticDark)
        c.fill(m.x + 4, d.y - 1, m.w - 8, 1, C.plasticShade)
        for k in stride(from: m.x + 5, to: m.maxX - 5, by: 2) { c[k, d.y - 1] = C.plastic }
        // a mug
        c.fill(m.maxX + 3, d.y - 5, 4, 5, C.white)
        c[m.maxX + 7, d.y - 4] = C.white
        c[m.maxX + 7, d.y - 3] = C.white
        c.fill(m.maxX + 3, d.y - 5, 4, 1, Pixel(0x6E4A3A))
        // the lamp's foot and neck
        c.fill(l.x + 1, d.y - 2, l.w - 2, 2, C.plasticDark)
        c.fill(l.x + l.w / 2, l.y + 6, 1, l.h - 8, C.plasticShade)
    }

    private func paintPlant(_ c: inout RoomCanvas, _ p: IRect) {
        c.fill(p.x + 2, p.maxY - 9, p.w - 4, 9, C.pot)
        c.fill(p.x + 1, p.maxY - 10, p.w - 2, 2, C.potLit)
        let leaves: [(Int, Int, Int)] = [(2, 6, 4), (7, 3, 4), (4, 12, 4), (9, 10, 3), (1, 15, 3), (6, 1, 3), (10, 16, 3)]
        for (lx, ly, r) in leaves {
            for y in -r...r { for x in -r...r where x * x + y * y * 2 <= r * r {
                c[p.x + lx + x, p.y + ly + y] = y < 0 ? C.leafLit : x > 0 ? C.leafDark : C.leaf
            } }
        }
        c.fill(p.x + p.w / 2, p.y + 6, 1, p.h - 16, C.leafDark)
    }

    private func paintBoomboxBody(_ c: inout RoomCanvas) {
        let b = layout.boombox
        // handle and aerial
        c.fill(b.x + 5, b.y, 1, 3, C.speakerRing)
        c.fill(b.maxX - 6, b.y, 1, 3, C.speakerRing)
        c.fill(b.x + 5, b.y, b.w - 10, 1, C.speakerRing)
        for k in 0..<10 { c[b.maxX - 3 - k / 2, b.y + 2 - k] = C.speakerRing }
        // the box
        c.fill(b.x - 1, b.y + 2, b.w + 2, b.h - 1, C.ink)
        c.fill(b.x, b.y + 3, b.w, b.h - 3, C.box)
        c.fill(b.x, b.y + 3, b.w, 1, C.boxLit)
        c.fill(b.x, b.maxY - 2, b.w, 2, C.boxDark)
        // the tape deck
        let mid = b.midX
        c.fill(mid - 5, b.y + 6, 10, 6, C.speaker)
        c.fill(mid - 4, b.y + 7, 8, 3, Pixel(0x2B2840))
        c[mid - 2, b.y + 8] = C.lilac
        c[mid + 1, b.y + 8] = C.lilac
    }

    private func paintChair(_ c: inout RoomCanvas) {
        let ch = layout.chair
        c.fill(ch.x + 2, ch.y, ch.w - 4, 9, C.chair)
        c.fill(ch.x + 2, ch.y, ch.w - 4, 1, C.chairLit)
        c.fill(ch.x + 2, ch.y, 1, 9, C.chairLit)
        c.fill(ch.x + 4, ch.y + 3, ch.w - 8, 4, C.chairDark)
        c.fill(ch.x, ch.y + 9, ch.w, 3, C.chair)
        c.fill(ch.x, ch.y + 9, ch.w, 1, C.chairLit)
        c.fill(ch.midX, ch.y + 12, 1, ch.h - 15, C.plasticDark)
        c.fill(ch.x + 1, ch.maxY - 3, ch.w - 2, 1, C.plasticDark)
        c[ch.x + 1, ch.maxY - 2] = C.ink
        c[ch.maxX - 2, ch.maxY - 2] = C.ink
        c[ch.midX, ch.maxY - 2] = C.ink
    }

    private func lightsY(_ x: Int) -> Int {
        let t = Double(x) / Double(layout.width)
        return 5 + Int((sin(t * .pi * 3) * 0.5 + 0.5) * 6)
    }

    // MARK: What moves

    private func paintWindow(_ c: inout RoomCanvas, _ inputs: RoomInputs, _ world: RoomWorld, time: Double) {
        let w = layout.window
        let sky = SkyPainter(scene: inputs.sky, width: w.w, height: w.h, bodyX: w.w * 68 / 100, bodyY: w.h / 4,
                             cloudTop: 0, still: inputs.reduceMotion).paint(at: time)
        for y in 0..<w.h { for x in 0..<w.w { c[w.x + x, w.y + y] = sky[x, y] } }
        if let bird = world.bird {
            let sprite = Sprites.bird(Int(time * 6))
            let bx = Int(bird.x), by = Int(bird.y)
            for sy in 0..<sprite.height { for sx in 0..<sprite.width {
                let x = bx + sx, y = by + sy
                if x >= 0, x < w.w, y >= 0, y < w.h, let col = sprite[sx, sy] { c[w.x + x, w.y + y] = col }
            } }
        }
        // the glazing bars, and a glint on the glass
        c.fill(w.midX - 1, w.y, 2, w.h, C.frame)
        c.fill(w.x, w.y + w.h * 45 / 100, w.w, 2, C.frame)
        c.fill(w.midX - 1, w.y, 1, w.h, C.frameLit)
        for k in 0..<5 { c.blend(w.x + 3 + k, w.y + 7 - k, C.white, 0.35) }
    }

    private func paintMonitor(_ c: inout RoomCanvas, _ inputs: RoomInputs, time: Double) {
        let m = layout.crt
        let s = IRect(x: m.x + 4, y: m.y + 4, w: m.w - 9, h: m.h - 12)
        let flicker = 0.85 + 0.15 * roomNoise(Int(time * 9))
        c.fill(s, C.screen)
        if inputs.music {
            // a little equaliser
            let bars = s.w / 3
            for b in 0..<bars {
                let level = 0.25 + 0.75 * abs(sin(time * (2.3 + Double(b) * 0.7) + Double(b) * 1.9))
                let h = max(1, Int(level * Double(s.h - 2)))
                for y in 0..<h {
                    let col = y > s.h - 5 ? C.pink : C.cyan
                    c.fill(s.x + 1 + b * 3, s.maxY - 1 - y, 2, 1, col)
                }
            }
        } else {
            // lines of something, scrolling slowly, and a cursor
            let scroll = Int(time / 1.6)
            for row in 0..<(s.h - 2) / 2 {
                let line = scroll + row
                let len = 3 + Int(roomNoise(line * 17) * Double(s.w - 6))
                c.fill(s.x + 2, s.y + 1 + row * 2, len, 1, roomNoise(line * 7) > 0.8 ? C.pink : C.cyanDim)
            }
            if Int(time * 2) % 2 == 0 { c.fill(s.x + 2, s.maxY - 3, 2, 2, C.cyan) }
        }
        // the scan lines, and the glass's glow
        for y in stride(from: s.y, to: s.maxY, by: 2) { for x in s.x..<s.maxX { c.blend(x, y, C.ink, 0.3) } }
        for x in (s.x - 1)...s.maxX { c.blend(x, s.y - 1, C.cyan, 0.3 * flicker); c.blend(x, s.maxY, C.cyan, 0.3 * flicker) }
        c[m.maxX - 6, m.maxY - 3] = Int(time) % 3 == 0 ? C.cyanDim : C.cyan
    }

    private func paintLamp(_ c: inout RoomCanvas, time: Double) {
        let l = layout.lamp
        // a shade like a little bell, the bulb glowing under it
        for row in 0..<6 {
            let inset = max(0, 3 - row / 2)
            c.fill(l.x + inset, l.y + row, l.w - inset * 2, 1, row == 0 ? Pixel(0xFF9EDF) : C.pink)
        }
        let pulse = 0.5 + 0.5 * sin(time * 0.8)
        c.fill(l.x + 3, l.y + 6, l.w - 6, 1, C.yellow.mixed(C.white, pulse * 0.5))
        guard style.glows else { return }
        for k in 1...3 { for x in (l.x + 2 - k)..<(l.maxX - 2 + k) where Dither.threshold(x, l.y + 6 + k) < 0.5 - Double(k) * 0.12 {
            c.blend(x, l.y + 6 + k, C.pink, 0.5)
        } }
    }

    private func paintLights(_ c: inout RoomCanvas, time: Double) {
        let colours = [C.pink, C.cyan, C.yellow, C.lilac]
        var i = 0
        for x in stride(from: 6, to: layout.width - 4, by: 9) {
            let y = lightsY(x) + 1
            let on = sin(time * 1.3 + Double(i) * 1.7) > -0.4
            let col = colours[i % colours.count]
            c[x, y] = on ? col : col.mixed(C.ink, 0.6)
            c[x, y + 1] = on ? col.mixed(C.white, 0.3) : col.mixed(C.ink, 0.7)
            if on { c.blend(x - 1, y, col, 0.3); c.blend(x + 1, y, col, 0.3); c.blend(x, y + 2, col, 0.3) }
            i += 1
        }
    }

    private func paintBoombox(_ c: inout RoomCanvas, music: Bool, time: Double) {
        let b = layout.boombox
        let beat = music && Int(time * 4) % 2 == 0
        for cx in [b.x + 7, b.maxX - 8] {
            let cy = b.y + 9
            for y in -5...5 { for x in -5...5 {
                let d = x * x + y * y
                if d <= 25 {
                    let cone = beat ? 13 : 9
                    c[cx + x, cy + y] = d > 18 ? C.speakerRing : d > cone ? C.speaker : d > 2 ? Pixel(0x2B2840) : Pixel(0x5A5578)
                }
            } }
        }
        c[b.x + 3, b.y + 4] = music ? (Int(time * 3) % 2 == 0 ? C.pink : C.cyan) : C.boxDark
        c[b.maxX - 4, b.y + 4] = music ? C.cyan : C.boxDark
    }

    /* The clock, in the heavy white lettering of the poster art the room
       takes after: leaning forward, a pixel of pink split off its left and
       cyan off its right, and a hard shadow dropped under it. Every dozen
       seconds or so a band of it slips sideways for a moment and the split
       widens, like a picture on a tape that has seen better days. */
    private func paintClock(_ c: inout RoomCanvas, _ text: String, time: Double, still: Bool) {
        let box = layout.clock, size = layout.clockSize
        let colonOn = still || time.truncatingRemainder(dividingBy: 1) < 0.5
        var m = HeavyType.Mask(width: box.w, height: box.h)
        var x0 = 0
        for ch in text {
            let colon = ch == ":"
            let advance = colon ? layout.clockColon : layout.clockDigit
            if !colon || colonOn {
                let g = HeavyType.mask(String(ch), size)
                let inset = (advance - g.width) / 2
                for y in 0..<min(g.height, box.h) {
                    let lean = Int(Double(box.h - 1 - y) * RoomLayout.lean)
                    for x in 0..<g.width where g[x, y] { m[x0 + inset + x + lean, y] = true }
                }
            }
            x0 += advance + 1
        }

        let period = 13.0
        let glitching = !still && time.truncatingRemainder(dividingBy: period) < 0.22
        let seed = Int(time / period)
        let bandTop = Int(roomNoise(seed) * Double(max(1, box.h - 4)))
        let slip = roomNoise(seed + 7) > 0.5 ? 3 : -3
        func shift(_ y: Int) -> Int { glitching && y >= bandTop && y < bandTop + 3 ? slip : 0 }
        func pass(_ dx: Int, _ dy: Int, _ color: Pixel) {
            for y in 0..<box.h {
                let sx = shift(y)
                for x in 0..<box.w where m[x, y] { c[box.x + x + dx + sx, box.y + y + dy] = color }
            }
        }
        for d in [3, 2, 1] { pass(d, d, C.shadow) }
        let split = glitching ? 2 : 1
        pass(-split, 0, C.splitPink)
        pass(split, 0, C.splitCyan)
        pass(0, 0, C.white)
        if glitching {
            for y in bandTop..<min(box.h, bandTop + 3) {
                for x in 0..<box.w where m[x, y] { c[box.x + x + slip, box.y + y] = C.cyan.mixed(C.white, 0.4) }
            }
        }
    }

    /// A line of the heavy lettering, centred on `x`; on a magenta label
    /// like the poster's, or white with a hard shadow.
    private func paintLabel(_ c: inout RoomCanvas, _ text: String, x cx: Int, y: Int, label: Bool, color: Pixel) -> Int {
        guard !text.isEmpty else { return y }
        let m = HeavyType.mask(text, layout.labelSize)
        let x0 = cx - m.width / 2
        if label {
            let r = IRect(x: x0 - 4, y: y - 1, w: m.width + 7, h: m.height + 1)
            c.fill(r.x + 1, r.y + 1, r.w, r.h, C.shadow)
            c.fill(r, C.label)
            c.fill(r.x, r.y, r.w, 1, C.labelLit)
            c.fill(r.x, r.maxY - 1, r.w, 1, C.labelDark)
        }
        for yy in 0..<m.height {
            for xx in 0..<m.width where m[xx, yy] {
                if !label { c[x0 + xx + 1, y + yy + 1] = C.shadow }
                c[x0 + xx, y + yy] = color
            }
        }
        return y + m.height + (label ? 1 : 0)
    }

    private func paintBed(_ c: inout RoomCanvas, _ world: RoomWorld, time: Double) {
        guard let sleeper = world.actors.first(where: { !$0.isCat && $0.doing == .sleep }),
              case .person(let look) = sleeper.kind else { return }
        let p = layout.pillow
        let head = Sprites.person(look, .asleep, blink: true, facing: 1)
        c.draw(head, x: p.x - 1, y: p.y - 8)
        // the covers pulled up to the chin, rising and falling
        let breath = Int(time / 2.2) % 2
        paintBlanket(&c, from: p.x, top: p.y + 2 - breath)
    }

    private func paintPeople(_ c: inout RoomCanvas, _ world: RoomWorld, time: Double) {
        let order = world.actors.filter { $0.present && !($0.doing == .sleep && !$0.isCat) }
            .sorted { ($0.lift > 0 ? 1 : 0, $0.y) < ($1.lift > 0 ? 1 : 0, $1.y) }
        for a in order {
            let blink = (time + a.seed * 1.7).truncatingRemainder(dividingBy: 4.3) < 0.14
            let sprite: Sprite
            switch a.kind {
            case .cat:
                let pose: Sprites.CatPose
                switch a.doing {
                case .walk: pose = .walk(Int(time * 8))
                case .sleep, .nap: pose = .curl
                default: pose = .sit
                }
                sprite = Sprites.cat(pose, blink: blink, facing: a.facing)
            case .person(let look):
                let f = Int(time * 8 + a.seed * 3)
                let pose: PersonPose
                switch a.doing {
                case .walk: pose = .walk(f)
                case .sit: pose = .sit
                case .chair: pose = .chair
                case .lookOut: pose = .back
                case .dance: pose = .dance(Int(time * 3 + a.seed))
                case .wave: pose = .wave(Int(time * 5))
                case .read: pose = .read
                default: pose = .stand
                }
                sprite = Sprites.person(look, pose, blink: blink, facing: a.facing)
            }
            let bob = a.doing == .dance && Int(time * 3 + a.seed) % 2 == 1 ? 1 : 0
            var x = Int(a.x.rounded()) - sprite.width / 2
            var bottom = Int((a.y - a.lift).rounded()) - bob
            if a.doing == .chair {
                // sat on the chair, which is in front of them from behind
                x = layout.chair.midX - sprite.width / 2
                bottom = layout.chair.y + 10
            }
            c.draw(sprite, x: x, y: bottom - sprite.height + 1)
            if a.doing == .chair { paintChair(&c) }
        }
    }

    private func paintEffects(_ c: inout RoomCanvas, _ world: RoomWorld, time: Double) {
        for e in world.effects {
            let age = time - e.born
            // the last third of a life, blinking out
            if age > e.life * 0.66, Int(age * 8) % 2 == 0 { continue }
            let sprite: Sprite
            switch e.kind {
            case .heart: sprite = Sprites.heart
            case .zee: sprite = Sprites.zee
            case .note: sprite = Sprites.note(Int(e.born * 10) % 2 == 0 ? C.cyan : C.pink)
            case .bang: sprite = Sprites.bang
            case .dots: sprite = Sprites.dots
            }
            let sway = e.kind == .note || e.kind == .zee ? Int((sin(age * 3 + e.born) * 2).rounded()) : 0
            c.draw(sprite, x: Int(e.x) + sway - sprite.width / 2, y: Int(e.y) - sprite.height)
        }
    }

    /// Night: every colour to a dim red by how bright it was.
    private func redden(_ c: inout RoomCanvas) {
        for i in c.pixels.indices {
            let p = c.pixels[i]
            let lum = (0.3 * Double(p.r) + 0.59 * Double(p.g) + 0.11 * Double(p.b)) / 255
            let l = pow(lum, 0.9)
            c.pixels[i] = Pixel(r: UInt8(min(255, l * 175)), g: UInt8(min(255, l * 16)), b: UInt8(min(255, l * 20)))
        }
    }
}
