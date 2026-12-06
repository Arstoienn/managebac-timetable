import CoreGraphics
import Foundation

/* Where everything in the room is, worked out from the size of the screen
   in the room's own pixels: four points each, so on an iPad mini on its
   side some 290 across and 190 down. The clock is in the middle of the
   wall; the window and the bed are on the left, the desk on the right, the
   boombox and the rug on the floor between. The popup hangs over the top
   right of the wall, so nothing that matters is put there. */
struct RoomLayout: Equatable {
    let width: Int
    let height: Int
    let floorY: Int
    let window: IRect
    let poster: IRect
    /// The mattress's top to the front of the frame.
    let bed: IRect
    /// The desk's top to its feet.
    let desk: IRect
    let crt: IRect
    let lamp: IRect
    let shelfY: Int
    let plant: IRect?
    let boombox: IRect
    let chair: IRect
    let rug: IRect
    /// The clock's lettering, in pixels to the em (`HeavyType`).
    let clockSize: CGFloat
    let clockDigit: Int
    let clockColon: Int
    let clockX: Int
    let clockY: Int
    /// The clock's box, its lean included.
    let clock: IRect
    /// The open wall the clock may take in any face, its foot where the date hangs.
    let clockArea: IRect
    /// The same reaching up to the fairy lights, right of the poster, for the
    /// faces set tall or in two lines.
    let clockAreaTall: IRect
    /// The date's lettering, and the weather's.
    let labelSize: CGFloat
    /// Where feet can be: across, and how far into the room.
    let walk: IRect

    /// How far the clock leans forward: a pixel across for so many up.
    static let lean = 0.14
    /// Room's pixels kept clear at the right for the popup, on its side.
    static let popupReach = 98

    init(width W: Int, height H: Int) {
        width = W
        height = H
        let wide = W >= H
        floorY = H * (wide ? 70 : 72) / 100
        // the clock goes in the open wall: between the window's curtains and
        // the popup on its side, under the window upright
        let left: Int, right: Int
        if wide {
            window = IRect(x: W * 5 / 100, y: H * 11 / 100, w: W * 18 / 100, h: H * 37 / 100)
            poster = IRect(x: W * 5 / 100 + W * 18 / 100 + 9, y: H * 11 / 100 + 3, w: 13, h: 19)
            bed = IRect(x: 3, y: floorY - 7, w: W * 28 / 100, h: 23)
            desk = IRect(x: W * 72 / 100, y: floorY - 16, w: W - 3 - W * 72 / 100, h: 28)
            boombox = IRect(x: W * 37 / 100, y: floorY - 4, w: 30, h: 16)
            left = window.maxX + 12
            right = W - Self.popupReach
            clockY = H * 39 / 100
        } else {
            window = IRect(x: W * 7 / 100, y: H * 7 / 100, w: W * 30 / 100, h: H * 20 / 100)
            poster = IRect(x: W * 7 / 100 + 3, y: H * 7 / 100 + H * 20 / 100 + 14, w: 13, h: 19)
            bed = IRect(x: 3, y: floorY - 7, w: W * 40 / 100, h: 23)
            desk = IRect(x: W * 62 / 100, y: floorY - 16, w: W - 3 - W * 62 / 100, h: 28)
            boombox = IRect(x: W * 42 / 100, y: floorY - 4, w: 30, h: 16)
            left = 10
            right = W - 10
            clockY = H * 42 / 100
        }
        clockX = (left + right) / 2
        // as big as fits, up to a size that still sits in a room
        var size: CGFloat = 48
        while size > 16, HeavyType.clockWidth(size) + Int(Double(HeavyType.height(size)) * Self.lean) > right - left {
            size -= 1
        }
        clockSize = size
        clockDigit = HeavyType.digitWidth(size)
        clockColon = HeavyType.width(":", size)
        let ch = HeavyType.height(size)
        let cw = HeavyType.clockWidth(size) + Int(Double(ch) * Self.lean)
        clock = IRect(x: clockX - cw / 2, y: clockY - ch / 2, w: cw, h: ch)
        let top = wide ? poster.maxY + 3 : window.maxY + 18
        clockArea = IRect(x: left + 2, y: min(top, clock.y), w: right - left - 4, h: clock.maxY - min(top, clock.y))
        let tallLeft = wide ? max(left, poster.maxX + 4) : left
        let tallTop = wide ? 16 : min(top, clock.y)
        clockAreaTall = IRect(x: tallLeft + 2, y: tallTop, w: right - tallLeft - 4, h: clock.maxY - tallTop)
        labelSize = max(10, (size * 0.3).rounded())
        crt = IRect(x: desk.x + 6, y: desk.y - 27, w: 34, h: 27)
        lamp = IRect(x: desk.maxX - 13, y: desk.y - 19, w: 10, h: 19)
        shelfY = crt.y - 10
        plant = wide ? IRect(x: desk.x - 14, y: floorY - 18, w: 12, h: 30) : nil
        chair = IRect(x: crt.midX - 8, y: floorY - 2, w: 16, h: 24)
        rug = IRect(x: W / 2 - W * 24 / 100, y: floorY + 22, w: W * 48 / 100, h: 22)
        walk = IRect(x: 10, y: floorY + 19, w: W - 20, h: max(4, H - 5 - (floorY + 19)))
    }

    /// Where the pillow is, for a head on it.
    var pillow: IRect { IRect(x: bed.x + 5, y: bed.y - 3, w: 12, h: 6) }
}

/// What the room is shown, from outside it.
struct RoomInputs: Equatable {
    var sky = SkyScene(sky: .clear, phase: .night, wind: 5)
    var night = false
    var music = false
    var homeworkSoon = false
    var clock = "00:00"
    var date = ""
    /// The temperature and the sky, under the date.
    var weather = ""
    var reduceMotion = false
}

/* Everyone in the room and what they are up to. Each of them, finished with
   one thing, picks another: wander somewhere, stand about, sit on the rug,
   look out of the window, read when homework is due, dance by the boombox
   while music is playing. Friends drop by now and then and go home again;
   at night the girl who lives here goes to bed and the cat curls up at her
   feet. A tap on any of them is answered. */
@MainActor
final class RoomWorld {
    struct Actor {
        enum Kind: Equatable { case person(Look), cat }
        enum Doing: Equatable { case idle, walk, sit, chair, read, dance, wave, lookOut, sleep, nap, perch, jump, away, chat }

        let id: Int
        let kind: Kind
        /// The one who lives here.
        let isHome: Bool
        var x: Double
        /// How far into the room the feet are: the floor's own row.
        var y: Double
        var facing = 1
        var doing = Doing.idle
        var until: TimeInterval = 0
        /// Walking to here, to do `then` on arriving, for so long.
        var goal: (x: Double, y: Double)?
        var then = Doing.idle
        var thenFor: ClosedRange<Double> = 3...6
        /// Pixels off the floor: on the bed, on the clock, mid-jump.
        var lift: Double = 0
        var jump: (from: Double, to: Double, start: TimeInterval, length: Double)?
        let seed: Double

        var isCat: Bool { kind == .cat }
        var present: Bool { doing != .away }
    }

    struct Effect {
        enum Kind { case heart, zee, note, bang, dots }
        let kind: Kind
        var x: Double
        var y: Double
        let born: TimeInterval
        let life: Double
    }

    struct Bird {
        var x: Double
        let y: Double
        let speed: Double
    }

    private(set) var actors: [Actor] = []
    private(set) var effects: [Effect] = []
    private(set) var bird: Bird?
    private(set) var layout: RoomLayout?
    var inputs = RoomInputs()
    private var last: TimeInterval?
    private var nextBird: TimeInterval = 0
    private var nextVisit: TimeInterval = 0
    private var nextNote: TimeInterval = 0
    private var nextZee: TimeInterval = 0

    func resize(_ layout: RoomLayout) {
        guard layout != self.layout else { return }
        let first = self.layout == nil
        self.layout = layout
        let w = layout.walk
        if first {
            actors = [
                Actor(id: 0, kind: .person(.mina), isHome: true, x: Double(w.x + w.w * 45 / 100), y: Double(w.y + w.h / 2), seed: 0.3),
                Actor(id: 1, kind: .cat, isHome: false, x: Double(w.x + w.w * 60 / 100), y: Double(w.y + w.h * 3 / 4), seed: 1.7),
                Actor(id: 2, kind: .person(.ren), isHome: false, x: Double(w.x + w.w * 70 / 100), y: Double(w.y + w.h / 3), seed: 2.9),
                Actor(id: 3, kind: .person(.sora), isHome: false, x: Double(w.x + w.w * 25 / 100), y: Double(w.y + w.h * 2 / 3), seed: 4.1),
            ]
        } else {
            // turned on its side: keep everyone, inside the new room
            for i in actors.indices {
                actors[i].x = min(Double(w.maxX), max(Double(w.x), actors[i].x))
                actors[i].y = min(Double(w.maxY), max(Double(w.y), actors[i].y))
                actors[i].goal = nil
                actors[i].lift = 0
                actors[i].jump = nil
                actors[i].until = 0
                if actors[i].doing != .away { actors[i].doing = .idle }
            }
        }
    }

    // MARK: Time

    func step(_ now: TimeInterval) {
        guard let layout else { return }
        let dt = min(0.25, max(0, now - (last ?? now)))
        last = now
        if nextVisit == 0 { nextVisit = now + .random(in: 60...150) }

        for i in actors.indices { update(i, now: now, dt: dt, layout) }

        // friends drop by now and then, by day
        if now > nextVisit {
            nextVisit = now + .random(in: 90...240)
            if !inputs.night, let i = actors.indices.filter({ !actors[$0].isHome && !actors[$0].isCat && !actors[$0].present }).randomElement() {
                arrive(i, now: now, layout)
            }
        }

        // the boombox's notes, and the sleepers' z's
        if inputs.music, now > nextNote {
            nextNote = now + .random(in: 0.6...1.1)
            effects.append(Effect(kind: .note, x: Double(layout.boombox.midX) + .random(in: -12...10),
                                  y: Double(layout.boombox.y + 2), born: now, life: 2.4))
        }
        if now > nextZee {
            nextZee = now + 1.4
            for a in actors where a.doing == .sleep || a.doing == .nap {
                let (x, y) = a.isCat ? (a.x + 4, a.y - a.lift - 6) : (Double(layout.pillow.maxX) + 2, Double(layout.pillow.y) - 8)
                effects.append(Effect(kind: .zee, x: x, y: y, born: now, life: 2.8))
            }
        }
        for i in effects.indices {
            effects[i].y -= dt * (effects[i].kind == .dots ? 0 : 6)
        }
        effects.removeAll { now - $0.born > $0.life }

        // a bird past the window, now and then, by day
        if var b = bird {
            b.x += b.speed * dt
            bird = b.x < -8 || b.x > Double(layout.window.w + 8) ? nil : b
        } else if now > nextBird {
            nextBird = now + .random(in: 25...70)
            if inputs.sky.phase != .night {
                let right = Bool.random()
                bird = Bird(x: right ? -6 : Double(layout.window.w + 6),
                            y: .random(in: 3...Double(max(4, layout.window.h / 2))), speed: (right ? 1 : -1) * .random(in: 9...15))
            }
        }
    }

    private func update(_ i: Int, now: TimeInterval, dt: Double, _ layout: RoomLayout) {
        var a = actors[i]
        defer { actors[i] = a }

        if let jump = a.jump {
            let t = min(1, (now - jump.start) / jump.length)
            a.lift = jump.from + (jump.to - jump.from) * t + sin(t * .pi) * 10
            if t >= 1 {
                a.lift = jump.to
                a.jump = nil
                a.doing = a.then
                a.until = now + .random(in: a.thenFor)
            }
            return
        }

        if let goal = a.goal {
            let dx = goal.x - a.x, dy = goal.y - a.y
            let distance = (dx * dx + dy * dy).squareRoot()
            let speed = a.isCat ? 20.0 : 13.0
            if distance < 1 {
                a.goal = nil
                arrived(&a, now: now, layout)
            } else {
                let step = min(distance, speed * dt)
                a.x += dx / distance * step
                a.y += dy / distance * step
                if abs(dx) > 0.5 { a.facing = dx > 0 ? 1 : -1 }
                a.doing = .walk
            }
            return
        }

        // night: everyone to bed, or home
        if inputs.night, a.doing != .sleep, a.doing != .away, a.until > now + 1, a.doing != .walk {
            a.until = now
        }
        if !inputs.night, a.doing == .sleep {
            // morning
            a.lift = 0
            a.doing = .idle
            a.until = now + 3
            if !a.isCat { a.x = Double(layout.bed.midX); a.y = Double(layout.walk.y + 1) }
        }
        guard now >= a.until else { return }
        if a.doing == .sleep || a.doing == .away { return }
        a.isCat ? decideCat(&a, now: now, layout) : decidePerson(&a, now: now, layout)
    }

    private func arrived(_ a: inout Actor, now: TimeInterval, _ layout: RoomLayout) {
        switch a.then {
        case .away:
            a.doing = .away
        case .sleep where a.isCat:
            // a hop up on to the foot of the bed
            a.jump = (from: 0, to: a.y - Double(layout.bed.y + 2), start: now, length: 0.6)
            a.then = .sleep
        case .perch:
            a.jump = (from: 0, to: a.y - Double(layout.clock.y - 1), start: now, length: 0.8)
            a.then = .perch
        case .lookOut, .chair:
            a.facing = 1
            a.doing = a.then
            a.until = now + .random(in: a.thenFor)
        default:
            a.doing = a.then
            a.until = now + .random(in: a.thenFor)
        }
        if a.doing == .chair {
            a.x = Double(layout.chair.midX)
            a.y = Double(layout.chair.maxY)
        }
    }

    private func go(_ a: inout Actor, to x: Double, _ y: Double, then: Actor.Doing, for time: ClosedRange<Double>) {
        a.goal = (x, y)
        a.then = then
        a.thenFor = time
        a.doing = .walk
    }

    private func randomSpot(_ layout: RoomLayout) -> (Double, Double) {
        let w = layout.walk
        return (.random(in: Double(w.x)...Double(w.maxX)), .random(in: Double(w.y)...Double(w.maxY)))
    }

    private func decidePerson(_ a: inout Actor, now: TimeInterval, _ layout: RoomLayout) {
        // up from the desk chair, back on the floor
        if a.doing == .chair { a.y = Double(layout.walk.y + 2) }
        if inputs.night {
            if a.isHome {
                go(&a, to: Double(layout.bed.midX), Double(layout.walk.y), then: .sleep, for: 1...2)
            } else {
                leave(&a, layout)
            }
            return
        }
        var choices: [(Double, () -> Void)] = []
        var b = a
        choices.append((3, { let (x, y) = self.randomSpot(layout); self.go(&b, to: x, y, then: .idle, for: 2...6) }))
        choices.append((2, { b.doing = .idle; b.until = now + .random(in: 3...7) }))
        choices.append((1.4, {
            let r = layout.rug
            self.go(&b, to: .random(in: Double(r.x + 10)...Double(r.maxX - 10)), .random(in: Double(r.y + 2)...Double(r.maxY - 3)),
                    then: .sit, for: 8...16)
        }))
        choices.append((1, { self.go(&b, to: Double(layout.window.midX), Double(layout.walk.y), then: .lookOut, for: 5...10) }))
        if inputs.music {
            choices.append((7, {
                let spot = Double(layout.boombox.midX) + .random(in: -30...30)
                self.go(&b, to: spot, .random(in: Double(layout.walk.y)...Double(layout.walk.y + 12)), then: .dance, for: 8...16)
            }))
        }
        if a.isHome {
            choices.append((inputs.homeworkSoon ? 4 : 1.2, {
                self.go(&b, to: Double(layout.chair.midX), Double(layout.walk.y), then: .chair, for: 15...30)
            }))
            choices.append((inputs.homeworkSoon ? 3 : 0.8, {
                let r = layout.rug
                self.go(&b, to: .random(in: Double(r.x + 10)...Double(r.maxX - 10)), Double(r.midY), then: .read, for: 10...20)
            }))
        } else {
            choices.append((0.5, { self.leave(&b, layout) }))
            if let friend = actors.first(where: { $0.id != a.id && !$0.isCat && $0.present && $0.doing == .idle }) {
                choices.append((2, {
                    let side: Double = friend.x > Double(layout.width / 2) ? -12 : 12
                    self.go(&b, to: friend.x + side, friend.y, then: .chat, for: 5...9)
                }))
            }
        }
        pick(choices)
        a = b
        if a.doing == .chat, let friend = actors.first(where: { $0.id != a.id && !$0.isCat && $0.present }) {
            a.facing = friend.x > a.x ? 1 : -1
            effects.append(Effect(kind: .dots, x: a.x + Double(a.facing * 5), y: a.y - 32, born: now, life: 2.2))
        }
    }

    private func decideCat(_ a: inout Actor, now: TimeInterval, _ layout: RoomLayout) {
        if a.lift > 0 {
            // down off the clock
            a.jump = (from: a.lift, to: 0, start: now, length: 0.7)
            a.then = .idle
            a.thenFor = 1...2
            return
        }
        if inputs.night {
            go(&a, to: Double(layout.bed.maxX - 12), Double(layout.walk.y), then: .sleep, for: 1...2)
            return
        }
        var choices: [(Double, () -> Void)] = []
        var b = a
        choices.append((3, { let (x, y) = self.randomSpot(layout); self.go(&b, to: x, y, then: .sit, for: 4...9) }))
        choices.append((2, { b.doing = .sit; b.until = now + .random(in: 5...12) }))
        choices.append((1, { let (x, y) = self.randomSpot(layout); self.go(&b, to: x, y, then: .nap, for: 20...40) }))
        if let home = actors.first(where: { $0.isHome && $0.present && $0.doing != .sleep }) {
            choices.append((2, { self.go(&b, to: home.x + (home.x > b.x ? -10 : 10), home.y + 2, then: .sit, for: 5...10) }))
        }
        choices.append((0.8, {
            let c = layout.clock
            self.go(&b, to: .random(in: Double(c.x + 6)...Double(c.maxX - 6)), Double(layout.walk.y), then: .perch, for: 20...45)
        }))
        pick(choices)
        a = b
    }

    private func pick(_ choices: [(Double, () -> Void)]) {
        let total = choices.reduce(0) { $0 + $1.0 }
        var roll = Double.random(in: 0..<total)
        for (weight, act) in choices {
            if roll < weight { act(); return }
            roll -= weight
        }
        choices.last?.1()
    }

    private func leave(_ a: inout Actor, _ layout: RoomLayout) {
        let right = a.x > Double(layout.width / 2)
        go(&a, to: right ? Double(layout.width + 10) : -10, a.y, then: .away, for: 1...1)
    }

    private func arrive(_ i: Int, now: TimeInterval, _ layout: RoomLayout) {
        let right = Bool.random()
        actors[i].x = right ? Double(layout.width + 10) : -10
        actors[i].y = .random(in: Double(layout.walk.y)...Double(layout.walk.maxY))
        let (x, y) = randomSpot(layout)
        go(&actors[i], to: x, y, then: .wave, for: 1.5...2)
        _ = now
    }

    /// Someone put somewhere, doing something, and left there: for pictures of the room.
    func place(_ id: Int, x: Double, y: Double, doing: Actor.Doing, facing: Int = 1, lift: Double = 0) {
        guard let i = actors.firstIndex(where: { $0.id == id }) else { return }
        actors[i].x = x
        actors[i].y = y
        actors[i].doing = doing
        actors[i].facing = facing
        actors[i].lift = lift
        actors[i].goal = nil
        actors[i].until = .greatestFiniteMagnitude
    }

    // MARK: Touch

    /// Where on the screen each one is drawn, to be tapped.
    func box(of a: Actor) -> IRect {
        let top = Int((a.y - a.lift).rounded())
        if a.isCat { return IRect(x: Int(a.x) - 7, y: top - 10, w: 14, h: 11) }
        return IRect(x: Int(a.x) - 7, y: top - 28, w: 14, h: 29)
    }

    /// A tap at a pixel of the room; whether anyone was there to answer it.
    @discardableResult
    func tap(x: Int, y: Int, now: TimeInterval) -> Bool {
        let order = actors.indices.sorted { actors[$0].y - actors[$0].lift > actors[$1].y - actors[$1].lift }
        guard let i = order.first(where: { actors[$0].present && actors[$0].doing != .sleep && box(of: actors[$0]).contains(x, y) })
        else {
            // the one asleep in bed
            if let layout, layout.pillow.contains(x, y + 4), let i = actors.firstIndex(where: { $0.isHome && $0.doing == .sleep }) {
                effects.append(Effect(kind: .zee, x: Double(layout.pillow.maxX), y: Double(layout.pillow.y - 6), born: now, life: 2))
                _ = i
                return true
            }
            return false
        }
        var a = actors[i]
        let head = a.y - a.lift - (a.isCat ? 12 : 30)
        if a.isCat {
            effects.append(Effect(kind: .bang, x: a.x, y: head, born: now, life: 1.2))
            if a.jump == nil {
                let rest = a.lift
                a.goal = nil
                a.then = a.doing == .walk ? .sit : a.doing
                a.thenFor = 3...6
                a.jump = (from: rest, to: rest, start: now, length: 0.4)
            }
        } else {
            effects.append(Effect(kind: .heart, x: a.x - 2, y: head, born: now, life: 1.6))
            if a.doing != .chair {
                a.goal = nil
                a.doing = .wave
                a.until = now + 1.8
            }
        }
        actors[i] = a
        return true
    }
}
