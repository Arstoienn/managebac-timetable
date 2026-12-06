import SwiftUI

/* The popup over the top right of the idle screen: one small window at a
   time, as an old computer put them up, a purple title bar with a heart
   and a close box, a pale body, bevelled buttons with their key in
   brackets. Every few seconds the next one pops up over it — the next
   school day, homework, Reminders, music — and the one before is left
   behind it for a moment. Back and Next turn them by hand and hold the
   turning a while; the close box puts them away for a minute.

   Everything is on a grid of two points, the font's own pixel, so the
   edges stay as sharp as the room's. */
enum Retro {
    static let u: CGFloat = 2
    static let outline = Color(pixel: Pixel(0x1B0F33))
    static let light = Color(pixel: Pixel(0xFFFFFF))
    static let shade = Color(pixel: Pixel(0x8A74C8))
    static let face = Color(pixel: Pixel(0xE9E1FF))
    static let body = Color(pixel: Pixel(0xF3EEFF))
    static let bar = [Pixel(0x4A22B8), Pixel(0x5C30D6), Pixel(0x7444EE), Pixel(0x8C5CFF)]
    static let text = Pixel(0x2B1A4F)
    static let dim = Pixel(0x7D6BAE)
    static let pink = Pixel(0xFF4FBF)
    static let white = Pixel(0xFFFFFF)
    /// The body's width, in the font's pixels.
    static let inner = 150
}

extension Color {
    init(pixel p: Pixel) {
        self.init(.sRGB, red: Double(p.r) / 255, green: Double(p.g) / 255, blue: Double(p.b) / 255)
    }
}

/// A line of the pixel font, two points to its pixel.
struct PixelText: View {
    let text: String
    var color = Retro.text
    var bold = false
    /// Cut short past this many of the font's pixels.
    var maxWidth: Int?
    /// Times the usual size: two points to the pixel at 1.
    var scale: CGFloat = 1

    var body: some View {
        let shown = maxWidth.map { PixelFont.fit(text, $0) } ?? text
        if let made = PixelFont.image(shown, color: color, bold: bold) {
            Image(decorative: made.image, scale: 1)
                .interpolation(.none)
                .resizable()
                .frame(width: CGFloat(made.width) * Retro.u * scale, height: CGFloat(PixelFont.lineHeight) * Retro.u * scale)
                .accessibilityLabel(text)
        }
    }
}

/// A bevelled button: light along the top and left, shade along the
/// bottom and right, the other way round while it is held down.
struct RetroButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let u = Retro.u
        let down = configuration.isPressed
        configuration.label
            .padding(.horizontal, 4 * u)
            .padding(.vertical, 0)
            .frame(minHeight: 13 * u)
            .background(Retro.face)
            .padding(.top, down ? 0 : u)
            .padding(.leading, down ? 0 : u)
            .padding(.bottom, down ? u : 0)
            .padding(.trailing, down ? u : 0)
            .background(down ? Retro.shade : Retro.light)
            .padding(.bottom, down ? 0 : u)
            .padding(.trailing, down ? 0 : u)
            .padding(.top, down ? u : 0)
            .padding(.leading, down ? u : 0)
            .background(down ? Retro.light : Retro.shade)
            .padding(u)
            .background(Retro.outline)
            .contentShape(.rect)
    }
}

/// A window: title bar, body, and a hard shadow.
struct RetroWindow<Content: View>: View {
    let title: String
    /// The body's width, in the font's pixels.
    let inner: Int
    /// What the close box does; no close box without it.
    let close: (() -> Void)?
    let content: Content

    init(title: String, inner: Int = Retro.inner, close: (() -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.inner = inner
        self.close = close
        self.content = content()
    }

    var body: some View {
        let u = Retro.u
        VStack(spacing: 0) {
            HStack(spacing: 3 * u) {
                PixelText(text: "♥", color: Retro.pink)
                PixelText(text: title, color: Retro.white, bold: true, maxWidth: inner - 30)
                Spacer(minLength: 0)
                if let close {
                    Button(action: close) {
                        PixelText(text: "×", color: Retro.text)
                            .frame(width: 7 * u, height: 7 * u)
                    }
                    .buttonStyle(RetroButtonStyle())
                    .accessibilityLabel("Put the popup away for a minute")
                } else {
                    Color.clear.frame(width: 7 * u, height: 11 * u)
                }
            }
            .padding(.leading, 4 * u)
            .padding(.trailing, 2 * u)
            .frame(height: 15 * u)
            .background {
                // the bar in four stripes of purple, darker to the left
                HStack(spacing: 0) {
                    ForEach(Retro.bar.indices, id: \.self) { i in Color(pixel: Retro.bar[i]) }
                }
            }
            content
                .padding(5 * u)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .background(Retro.body)
        }
        // as wide as the body's lines, and no wider: the title bar's spacer would take the screen
        .frame(width: CGFloat(inner + 10) * u)
        .padding(u)
        .background(Retro.face)
        .padding(.top, u)
        .padding(.leading, u)
        .background(Retro.light)
        .padding(.bottom, u)
        .padding(.trailing, u)
        .background(Retro.shade)
        .padding(u)
        .background(Retro.outline)
        .background(Retro.outline.opacity(0.55).offset(x: 3 * u, y: 3 * u))
    }
}

// MARK: - The cards

enum IdleCard: Int, CaseIterable {
    case classes, homework, agenda, music
}

struct IdlePopup: View {
    let night: Bool
    @State private var index = 0
    @State private var generation = 0
    @State private var hidden = false
    @State private var heldUntil = Date.distantPast
    @State private var lastTurn = Date.now

    private var cards: [IdleCard] { IdleCard.allCases }
    /// Once a second, to see whether it is time for the next card. Read in
    /// a loop of its own, the state was the view's as it first was, and a
    /// card held by a tap went on turning regardless.
    private static let ticker = Timer.publish(every: 1, tolerance: 0.2, on: .main, in: .common).autoconnect()

    var body: some View {
        TimelineView(.everyMinute) { context in
            ZStack(alignment: .topTrailing) {
                if !hidden {
                    // the one before, only its frame left peeking out from behind
                    RetroWindow(title: title(of: cards[(index + cards.count - 1) % cards.count], now: context.date)) {
                    } content: {
                        Color.clear.frame(height: 20 * Retro.u)
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .brightness(-0.2)
                    .offset(x: -7 * Retro.u, y: -7 * Retro.u)
                    .opacity(0.7)
                    .id("behind \(generation)")
                    card(cards[index], now: context.date)
                        .id(generation)
                        .transition(.asymmetric(insertion: .scale(scale: 0.86, anchor: .topTrailing).combined(with: .opacity),
                                                removal: .opacity))
                }
            }
        }
        // at night the windows go the room's dim red too, and dimmer than it: a pale
        // window is the brightest thing in a dark bedroom
        .grayscale(night ? 1 : 0)
        .colorMultiply(night ? Color(red: 0.42, green: 0.04, blue: 0.05) : .white)
        .onReceive(Self.ticker) { now in
            guard now >= heldUntil, now.timeIntervalSince(lastTurn) >= 9 else { return }
            if hidden {
                withAnimation(.spring(duration: 0.3, bounce: 0.3)) { hidden = false }
            }
            turn(1)
        }
    }

    private func turn(_ by: Int) {
        lastTurn = .now
        withAnimation(.spring(duration: 0.28, bounce: 0.3)) {
            index = (index + by + cards.count) % cards.count
            generation += 1
        }
    }

    private func held(_ by: Int) {
        turn(by)
        heldUntil = .now.addingTimeInterval(30)
    }

    @ViewBuilder
    private func card(_ card: IdleCard, now: Date) -> some View {
        RetroWindow(title: title(of: card, now: now)) {
            withAnimation(.easeOut(duration: 0.2)) { hidden = true }
            heldUntil = .now.addingTimeInterval(60)
        } content: {
            VStack(alignment: .leading, spacing: 4 * Retro.u) {
                switch card {
                case .classes: ClassesBody(now: now)
                case .homework: HomeworkBody(now: now)
                case .agenda: AgendaBody(now: now)
                case .music: MusicBody()
                }
                HStack(spacing: 3 * Retro.u) {
                    Spacer(minLength: 0)
                    Button { held(-1) } label: { PixelText(text: "BACK(B)") }
                        .keyboardShortcut("b", modifiers: [])
                    Button { held(1) } label: { PixelText(text: "NEXT(N)") }
                        .keyboardShortcut("n", modifiers: [])
                }
                .buttonStyle(RetroButtonStyle())
            }
        }
    }

    private func title(of card: IdleCard, now: Date) -> String {
        switch card {
        case .classes:
            let snapshot = Timetable.snapshot(at: now)
            return "\(snapshot.dayLabel) \(Self.dotted(snapshot.dayDate))"
        case .homework: return "Homework"
        case .agenda: return "Agenda"
        case .music: return "Now Playing"
        }
    }

    static func dotted(_ date: Date) -> String {
        let c = Timetable.calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d.%02d.%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// "TODAY", "TMRW", "FRI", "20 NOV": short enough to line the titles up.
    static func shortDay(_ date: Date, from now: Date) -> String {
        let cal = Timetable.calendar
        if cal.isDate(date, inSameDayAs: now) { return "TODAY" }
        if let t = cal.date(byAdding: .day, value: 1, to: now), cal.isDate(date, inSameDayAs: t) { return "TMRW" }
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: date)).day ?? 0
        let english = Locale(identifier: "en_GB")
        if days > 0, days < 7 { return date.formatted(.dateTime.weekday(.abbreviated).locale(english)).uppercased() }
        return date.formatted(.dateTime.day().month(.abbreviated).locale(english)).uppercased()
    }
}

/// A line with a short column on the left and the rest beside it.
private struct Row: View {
    let left: String
    let text: String
    var leftColor = Retro.dim
    var leftWidth = 32

    var body: some View {
        HStack(spacing: 3 * Retro.u) {
            PixelText(text: left, color: leftColor)
                .frame(width: CGFloat(leftWidth) * Retro.u, alignment: .leading)
            PixelText(text: text, maxWidth: Retro.inner - leftWidth - 3)
        }
    }
}

struct ClassesBody: View {
    let now: Date

    var body: some View {
        let snapshot = Timetable.snapshot(at: now)
        // a double period is one line
        var lessons: [TimedSegment] = []
        for block in snapshot.day where block.segment.isLesson {
            if let last = lessons.last, last.segment.title == block.segment.title, last.end >= block.start.addingTimeInterval(-60 * 10) {
                continue
            }
            lessons.append(block)
        }
        return VStack(alignment: .leading, spacing: Retro.u) {
            if let d = Timetable.cycleDay(of: snapshot.dayDate), !lessons.isEmpty {
                PixelText(text: "\(Timetable.weekName(d / 5)) · Day \(d % 5 + 1)", color: Retro.dim)
            }
            if lessons.isEmpty {
                PixelText(text: "No school ahead. ♥")
            }
            ForEach(lessons.prefix(9)) { block in
                Row(left: Timetable.hhmm(block.start), text: block.segment.title)
            }
        }
    }
}

struct HomeworkBody: View {
    let now: Date

    var body: some View {
        let homework = Homework.shared
        let start = Timetable.calendar.startOfDay(for: now)
        let due = homework.tasks.filter { $0.due >= start }.sorted { $0.due < $1.due }
        VStack(alignment: .leading, spacing: Retro.u) {
            switch homework.status {
            case .signedOut:
                PixelText(text: "Sign in to ManageBac in")
                PixelText(text: "Settings to see it here.")
            case .expired, .signedIn:
                if homework.status == .expired { PixelText(text: "Signed out of ManageBac.", color: Retro.pink) }
                if due.isEmpty {
                    PixelText(text: homework.fetched == nil ? "Looking…" : "Nothing due. ♥")
                }
                ForEach(due.prefix(6)) { task in
                    Row(left: IdlePopup.shortDay(task.due, from: now), text: task.title,
                        leftColor: task.due < now.addingTimeInterval(86400) ? Retro.pink : Retro.dim)
                }
            }
        }
    }
}

struct AgendaBody: View {
    let now: Date

    var body: some View {
        let agenda = Agenda.shared
        VStack(alignment: .leading, spacing: Retro.u) {
            switch agenda.access {
            case .unasked:
                PixelText(text: "Show your Reminders here?")
                Button { Task { await agenda.ask() } } label: { PixelText(text: "ALLOW") }
                    .buttonStyle(RetroButtonStyle())
            case .refused:
                PixelText(text: "Reminders are off for Timetable:")
                PixelText(text: "Settings › Privacy › Reminders.")
            case .allowed:
                if agenda.items.isEmpty { PixelText(text: "All done. ♥") }
                ForEach(agenda.items.prefix(6)) { item in
                    Button { agenda.complete(item) } label: {
                        HStack(spacing: 3 * Retro.u) {
                            PixelText(text: item.done ? "☑" : "☐", color: item.done ? Retro.pink : Retro.text)
                            PixelText(text: item.title, color: item.done ? Retro.dim : Retro.text, maxWidth: Retro.inner - 50)
                            Spacer(minLength: 0)
                            if let due = item.due {
                                PixelText(text: IdlePopup.shortDay(due, from: now),
                                          color: due < now ? Retro.pink : Retro.dim)
                            }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Tick off \(item.title)")
                }
            }
        }
    }
}

struct MusicBody: View {
    var body: some View {
        let music = NowPlaying.shared
        let u = Retro.u
        if !music.allowed, !IdleMode.testing.contains("music") {
            VStack(alignment: .leading, spacing: u) {
                PixelText(text: music.askedBefore ? "Music is off for Timetable:" : "See what Music is playing?")
                if music.askedBefore {
                    PixelText(text: "Settings › Privacy › Media.")
                } else {
                    Button { Task { await music.ask() } } label: { PixelText(text: "ALLOW") }
                        .buttonStyle(RetroButtonStyle())
                }
            }
        } else {
            HStack(alignment: .top, spacing: 5 * u) {
                Group {
                    if let cover = music.cover {
                        Image(decorative: cover, scale: 1)
                            .interpolation(.none)
                            .resizable()
                    } else {
                        Color(pixel: Pixel(0x2B1A4F))
                            .overlay { PixelText(text: "♪", color: Retro.pink) }
                    }
                }
                .frame(width: CGFloat(NowPlaying.coverSize) * 2 * u, height: CGFloat(NowPlaying.coverSize) * 2 * u)
                .padding(u)
                .background(Retro.outline)
                VStack(alignment: .leading, spacing: u) {
                    PixelText(text: music.title ?? "Nothing playing.", bold: true, maxWidth: Retro.inner - 60)
                    PixelText(text: music.artist ?? "Open Music, or press play.", color: Retro.dim, maxWidth: Retro.inner - 60)
                    HStack(spacing: 2 * u) {
                        Button { music.previous() } label: { PixelText(text: "◀◀") }
                            .accessibilityLabel("Previous")
                        Button { music.playPause() } label: { PixelText(text: music.isPlaying ? "❚" : "▶") }
                            .accessibilityLabel(music.isPlaying ? "Pause" : "Play")
                        Button { music.next() } label: { PixelText(text: "▶▶") }
                            .accessibilityLabel("Next")
                    }
                    .buttonStyle(RetroButtonStyle())
                    .padding(.top, 2 * u)
                }
            }
        }
    }
}
