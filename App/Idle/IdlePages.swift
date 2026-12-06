import SwiftUI

/* The idle screen's other two pages, a swipe to the left of the room each:
   what is playing, as big as the screen allows, and then everything at
   once — the next school day, homework, the agenda and the music, each in
   a window of its own. Every window, here and over the room, can be picked
   up by a finger and put anywhere, and stays where it is put. */

/// Picked up by a finger and put anywhere in `area`, and left there: its
/// top left kept under `key`, on the room's four-point grid.
struct Movable<Content: View>: View {
    let area: CGRect
    /// Where it goes before it is first moved, given its size.
    let start: (CGSize) -> CGPoint
    var picked: () -> Void = {}
    let content: Content

    @AppStorage private var x: Double
    @AppStorage private var y: Double
    @GestureState private var drag = CGSize.zero
    @State private var size = CGSize.zero

    init(key: String, area: CGRect, start: @escaping (CGSize) -> CGPoint, picked: @escaping () -> Void = {},
         @ViewBuilder content: () -> Content) {
        self.area = area
        self.start = start
        self.picked = picked
        self.content = content()
        _x = AppStorage(wrappedValue: -1, "idleWindow.\(key).x")
        _y = AppStorage(wrappedValue: -1, "idleWindow.\(key).y")
    }

    private var resting: CGPoint {
        x >= 0 && y >= 0 ? CGPoint(x: x, y: y) : start(size)
    }

    /// Inside the area, on the grid.
    private func place(_ p: CGPoint, by t: CGSize) -> CGPoint {
        let maxX = max(area.minX, area.maxX - size.width), maxY = max(area.minY, area.maxY - size.height)
        let px = min(maxX, max(area.minX, p.x + t.width)), py = min(maxY, max(area.minY, p.y + t.height))
        return CGPoint(x: (px / 4).rounded() * 4, y: (py / 4).rounded() * 4)
    }

    var body: some View {
        let at = place(resting, by: drag)
        content
            .fixedSize()
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .scaleEffect(drag == .zero ? 1 : 1.02, anchor: .topLeading)
            .offset(x: at.x, y: at.y)
            .highPriorityGesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .global)
                    .updating($drag) { value, state, _ in state = value.translation }
                    .onChanged { _ in picked() }
                    .onEnded { value in
                        let p = place(resting, by: value.translation)
                        x = p.x
                        y = p.y
                    }
            )
            .animation(.snappy(duration: 0.2), value: drag == .zero)
    }
}

// MARK: - Now playing

/// The music, the whole screen of it: the cover big, the song and singer,
/// how far through, and the buttons.
struct NowPlayingPage: View {
    let night: Bool

    var body: some View {
        let music = NowPlaying.shared
        let u = Retro.u
        ZStack {
            Color(pixel: Pixel(0x140C27))
            if !music.allowed, !IdleMode.testing.contains("music") {
                VStack(spacing: 12 * u) {
                    PixelText(text: "♪", color: Retro.pink, scale: 4)
                    PixelText(text: music.askedBefore ? "Music is off for Timetable:" : "See what Music is playing?",
                              color: Retro.white, scale: 2)
                    if music.askedBefore {
                        PixelText(text: "Settings › Privacy › Media.", color: Pixel(0xB79CFF), scale: 2)
                    } else {
                        Button { Task { await music.ask() } } label: { PixelText(text: "ALLOW", scale: 2) }
                            .buttonStyle(RetroButtonStyle())
                    }
                }
            } else {
                HStack(alignment: .center, spacing: 24 * u) {
                    cover(music)
                    VStack(alignment: .leading, spacing: 9 * u) {
                        PixelText(text: "♪ NOW PLAYING", color: Retro.pink, bold: true, scale: 1.5)
                        PixelText(text: music.title ?? "Nothing playing.", color: Retro.white, bold: true, maxWidth: 100, scale: 3)
                        PixelText(text: music.artist ?? "Open Music, or press play.", color: Pixel(0xB79CFF), maxWidth: 140, scale: 2)
                        TimelineView(.periodic(from: .now, by: 1)) { _ in progress(music) }
                        HStack(spacing: 6 * u) {
                            Button { music.previous() } label: { PixelText(text: "◀◀", scale: 2) }
                                .accessibilityLabel("Previous")
                            Button { music.playPause() } label: { PixelText(text: music.isPlaying ? "❚" : "▶", scale: 2) }
                                .accessibilityLabel(music.isPlaying ? "Pause" : "Play")
                                .keyboardShortcut(.space, modifiers: [])
                            Button { music.next() } label: { PixelText(text: "▶▶", scale: 2) }
                                .accessibilityLabel("Next")
                        }
                        .buttonStyle(RetroButtonStyle())
                        .padding(.top, 4 * u)
                    }
                    .frame(maxWidth: 210 * u, alignment: .leading)
                }
            }
        }
        .grayscale(night ? 1 : 0)
        .colorMultiply(night ? Color(red: 0.42, green: 0.04, blue: 0.05) : .white)
    }

    private func cover(_ music: NowPlaying) -> some View {
        let side: CGFloat = 48 * 7
        return VStack(spacing: 6 * Retro.u) {
            Group {
                if let art = music.coverLarge {
                    Image(decorative: art, scale: 1).interpolation(.none).resizable()
                } else {
                    Color(pixel: Pixel(0x2B1A4F)).overlay { PixelText(text: "♪", color: Retro.pink, scale: 6) }
                }
            }
            .frame(width: side, height: side)
            .padding(2 * Retro.u)
            .background(Retro.outline)
            .background(Retro.outline.opacity(0.6).offset(x: 4 * Retro.u, y: 4 * Retro.u))
            equaliser(music)
        }
    }

    /// Blocks along a bar, filled as far as the song has got, and the times.
    private func progress(_ music: NowPlaying) -> some View {
        let blocks = 30
        let total = music.duration, done = music.elapsed
        let filled = total > 0 ? Int(Double(blocks) * min(1, done / total)) : 0
        func clock(_ t: TimeInterval) -> String { String(format: "%d:%02d", Int(t) / 60, Int(t) % 60) }
        return VStack(alignment: .leading, spacing: 3 * Retro.u) {
            HStack(spacing: Retro.u) {
                ForEach(0..<blocks, id: \.self) { i in
                    Rectangle().fill(Color(pixel: i < filled ? Retro.pink : Pixel(0x3A2766)))
                        .frame(width: 5 * Retro.u, height: 6 * Retro.u)
                }
            }
            HStack {
                PixelText(text: clock(done), color: Pixel(0xB79CFF))
                Spacer()
                PixelText(text: total > 0 ? clock(total) : "-:--", color: Pixel(0xB79CFF))
            }
            .frame(width: CGFloat(blocks) * 6 * Retro.u - Retro.u)
        }
    }

    /// Bars that jump with the music, a block at a time.
    private func equaliser(_ music: NowPlaying) -> some View {
        TimelineView(.periodic(from: .now, by: 1.0 / 8)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(alignment: .bottom, spacing: 2 * Retro.u) {
                ForEach(0..<16, id: \.self) { b in
                    let level = music.isPlaying ? 0.2 + 0.8 * abs(sin(t * (2.1 + Double(b) * 0.37) + Double(b) * 1.3)) : 0.08
                    let n = max(1, Int(level * 8))
                    VStack(spacing: Retro.u) {
                        ForEach(0..<n, id: \.self) { k in
                            Rectangle().fill(Color(pixel: k >= 6 ? Retro.pink : Pixel(0x5EF2FF)))
                                .frame(width: 8 * Retro.u, height: 3 * Retro.u)
                        }
                    }
                    .rotationEffect(.degrees(180))
                }
            }
            .frame(height: 8 * 4 * Retro.u, alignment: .bottom)
        }
    }
}

// MARK: - Everything

/// The next school day, homework, the agenda and the music, each in its own
/// window, to be moved about; the time along the top.
struct AllDataPage: View {
    let now: Date
    let night: Bool
    let size: CGSize
    @State private var front = "classes"

    var body: some View {
        let pad: CGFloat = 28
        let area = CGRect(x: pad, y: 64, width: size.width - 2 * pad, height: size.height - 64 - 72)
        let column = (size.width - 2 * pad) / 3
        let snapshot = Timetable.snapshot(at: now)
        ZStack(alignment: .topLeading) {
            Color(pixel: Pixel(0x140C27))
            HStack(spacing: 6 * Retro.u) {
                PixelText(text: Timetable.hhmm(now), color: Retro.white, scale: 3)
                PixelText(text: now.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)
                    .locale(Locale(identifier: "en_GB"))).replacingOccurrences(of: ",", with: "").uppercased(),
                          color: Pixel(0xB79CFF), scale: 2)
            }
            .offset(x: pad, y: 14)
            window("classes", area, CGPoint(x: pad, y: 64)) {
                RetroWindow(title: "\(snapshot.dayLabel) \(IdlePopup.dotted(snapshot.dayDate))") { ClassesBody(now: now) }
            }
            window("homework", area, CGPoint(x: pad + column, y: 64)) {
                RetroWindow(title: "Homework") { HomeworkBody(now: now) }
            }
            window("agenda", area, CGPoint(x: pad + 2 * column, y: 64)) {
                RetroWindow(title: "Agenda") { AgendaBody(now: now) }
            }
            window("music", area, CGPoint(x: pad + column, y: 64 + 300)) {
                RetroWindow(title: "Now Playing") { MusicBody() }
            }
        }
        .grayscale(night ? 1 : 0)
        .colorMultiply(night ? Color(red: 0.42, green: 0.04, blue: 0.05) : .white)
    }

    private func window<W: View>(_ key: String, _ area: CGRect, _ start: CGPoint, @ViewBuilder _ content: () -> W) -> some View {
        Movable(key: "all.\(key)", area: area, start: { _ in start }, picked: { if front != key { front = key } }, content: content)
            .zIndex(front == key ? 1 : 0)
    }
}

/// Which of the three pages is up: a square for each.
struct PageDots: View {
    let page: Int
    let count: Int

    var body: some View {
        HStack(spacing: 4 * Retro.u) {
            ForEach(0..<count, id: \.self) { i in
                Rectangle()
                    .fill(Color(pixel: i == page ? Pixel(0xF7F0FF) : Pixel(0x4A3A78)))
                    .frame(width: 4 * Retro.u, height: 4 * Retro.u)
            }
        }
    }
}
