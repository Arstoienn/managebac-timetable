import SwiftUI
import UIKit

/* The idle screen: three pages side by side, a swipe apart. The room
   first, its clock in the middle of the wall and the popup over it; a swipe
   to the left, what is playing, filling the screen; another, everything at
   once, each in a window. The popup and the windows can be dragged
   anywhere and stay there. A tap on anyone in the room is answered. EXIT,
   in the bottom corner on every page, closes it (Escape too).

   The iPad mini's screen is OLED, and this one is left up all night, so
   every couple of minutes the whole of it moves a pixel or two, as StandBy
   does, and no pixel is lit in the same place hour after hour. */
struct IdleScreen: View {
    let weather: WeatherModel

    @State private var world = RoomWorld()
    @State private var shift = CGSize.zero
    @State private var page = 0
    @GestureState private var swipe: CGFloat = 0
    @AppStorage(IdleMode.bedtimeKey) private var bedtime = IdleMode.standardBedtime
    @AppStorage(IdleMode.wakeKey) private var wake = IdleMode.standardWake
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private static let pages = 3
    private static let red = Color(red: 0.42, green: 0.04, blue: 0.05)

    var body: some View {
        TimelineView(.everyMinute) { context in
            let now = context.date
            let night = IdleMode.isNight(at: now, bedtime: bedtime, wake: wake)
            GeometryReader { geo in
                // four points to the room's pixel: a whole number of the screen's own
                let pixel = (4 * displayScale).rounded() / displayScale
                let w = geo.size.width
                ZStack(alignment: .topLeading) {
                    room(now: now, night: night, pixel: pixel, size: geo.size)
                        .offset(x: offset(of: 0, w))
                    NowPlayingPage(night: night)
                        .frame(width: w, height: geo.size.height)
                        .offset(x: offset(of: 1, w))
                    AllDataPage(now: now, night: night, size: geo.size)
                        .frame(width: w, height: geo.size.height)
                        .offset(x: offset(of: 2, w))
                }
                .frame(width: w, height: geo.size.height, alignment: .topLeading)
                .contentShape(.rect)
                .gesture(
                    DragGesture(minimumDistance: 24)
                        .updating($swipe) { value, state, _ in
                            if abs(value.translation.width) > abs(value.translation.height) { state = value.translation.width }
                        }
                        .onEnded { value in
                            let t = value.translation.width, flung = value.predictedEndTranslation.width
                            guard abs(t) > abs(value.translation.height) else { return }
                            if t < -w * 0.18 || flung < -w * 0.5 { turn(to: page + 1) }
                            if t > w * 0.18 || flung > w * 0.5 { turn(to: page - 1) }
                        }
                )
                .overlay(alignment: .bottomLeading) {
                    Button {
                        IdleMode.shared.close()
                    } label: {
                        PixelText(text: "× EXIT")
                    }
                    .buttonStyle(RetroButtonStyle())
                    .keyboardShortcut(.cancelAction)
                    .accessibilityLabel("Leave the idle screen")
                    .colorMultiply(night ? Self.red : .white)
                    .opacity(0.85)
                    .padding(.leading, 7 * pixel)
                    .padding(.bottom, 6 * pixel)
                }
                .overlay(alignment: .bottom) {
                    PageDots(page: page, count: Self.pages)
                        .colorMultiply(night ? Self.red : .white)
                        .padding(.bottom, 8 * pixel)
                        .allowsHitTesting(false)
                }
                .offset(shift)
            }
            .onChange(of: night, initial: true) { _, night in
                if scenePhase == .active { Dimmer.shared.night(night) }
            }
            .onChange(of: scenePhase) { _, phase in
                Dimmer.shared.night(phase == .active && night)
            }
        }
        .background(.black)
        .ignoresSafeArea()
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .preferredColorScheme(.dark)
        .onDisappear { Dimmer.shared.night(false) }
        .task {
            NowPlaying.shared.start()
            Agenda.shared.start()
            while !Task.isCancelled {
                await weather.refresh()
                await Homework.shared.refresh()
                try? await Task.sleep(for: .seconds(120))
            }
        }
        .task {
            // the player's own notices are known to go missing
            while !Task.isCancelled {
                NowPlaying.shared.read()
                try? await Task.sleep(for: .seconds(5))
            }
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(150))
                let pixel = (4 * displayScale).rounded() / displayScale
                shift = CGSize(width: CGFloat(Int.random(in: -2...2)) * pixel, height: CGFloat(Int.random(in: -2...2)) * pixel)
            }
        }
    }

    /// Where page `i` sits across: the page up at nought, the finger's pull
    /// added, and a pull past either end held back.
    private func offset(of i: Int, _ w: CGFloat) -> CGFloat {
        var pull = swipe
        if (page == 0 && pull > 0) || (page == Self.pages - 1 && pull < 0) { pull /= 3 }
        return CGFloat(i - page) * w + pull
    }

    private func turn(to new: Int) {
        let target = min(Self.pages - 1, max(0, new))
        guard target != page else { return }
        withAnimation(.snappy(duration: 0.35)) { page = target }
    }

    /// The room, and the popup over it to be moved about.
    private func room(now: Date, night: Bool, pixel: CGFloat, size: CGSize) -> some View {
        let pad = 7 * pixel
        return ZStack(alignment: .topLeading) {
            RoomLayer(world: world, inputs: inputs(at: now, night: night), pixel: pixel,
                      rate: scenePhase != .active || page != 0 ? 0 : reduceMotion ? 2 : 12)
            Color.clear
                .contentShape(.rect)
                .onTapGesture { point in tapped(point, pixel: pixel) }
            Movable(key: "popup", area: CGRect(x: pad, y: pad, width: size.width - 2 * pad, height: size.height - 2 * pad),
                    start: { CGPoint(x: size.width - pad - $0.width, y: pad) }) {
                IdlePopup(night: night)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private func inputs(at now: Date, night: Bool) -> RoomInputs {
        var inputs = RoomInputs()
        inputs.sky = weather.scene(at: now)
        inputs.night = night
        inputs.music = NowPlaying.shared.isPlaying
        inputs.homeworkSoon = Homework.shared.tasks.contains { $0.due > now && $0.due < now.addingTimeInterval(2 * 86400) }
        inputs.clock = Timetable.hhmm(now)
        inputs.date = now.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(Locale(identifier: "en_GB")))
            .replacingOccurrences(of: ",", with: "").uppercased()
        if let current = weather.current {
            // the heavy face's degree sign is a wide one; its ℃ is made for it
            let degrees = Weather.degrees(current.temperature)
                .replacingOccurrences(of: "°C", with: "℃").replacingOccurrences(of: "°F", with: "℉")
            inputs.weather = "\(degrees) · \(current.sky.label(isDay: current.isDay).uppercased())"
        }
        inputs.reduceMotion = reduceMotion
        return inputs
    }

    private func tapped(_ point: CGPoint, pixel: CGFloat) {
        let x = Int(point.x / pixel) + RoomView.margin
        let y = Int(point.y / pixel) + RoomView.margin
        world.tap(x: x, y: y, now: Date.now.timeIntervalSinceReferenceDate)
    }
}

/// The room's frames on a layer of their own, by a timer of their own, as
/// the sky's are (`SkyLayer`): SwiftUI is not told of each one.
struct RoomLayer: UIViewRepresentable {
    let world: RoomWorld
    let inputs: RoomInputs
    let pixel: CGFloat
    /// Frames a second; nought holds it still.
    let rate: Double

    func makeUIView(context: Context) -> RoomView { RoomView(world: world) }
    func updateUIView(_ view: RoomView, context: Context) { view.show(inputs, pixel: pixel, rate: rate) }
    static func dismantleUIView(_ view: RoomView, coordinator: ()) { view.stop() }
}

final class RoomView: UIView {
    /// Pixels painted past each edge, for the screen's slow wander to move into.
    static let margin = 2
    /// The room's look and the clock's face (`RoomStyles.swift`, `ClockFaces.swift` have the others).
    static let style = RoomStyle.flat
    static let face = ClockFace.japanese

    private let picture = CALayer()
    private let world: RoomWorld
    private var inputs = RoomInputs()
    private var pixel: CGFloat = 4
    private var rate = 0.0
    private var timer: Timer?

    init(world: RoomWorld) {
        self.world = world
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .black
        picture.anchorPoint = .zero
        picture.contentsGravity = .resize
        picture.magnificationFilter = .nearest
        layer.addSublayer(picture)
    }

    required init?(coder: NSCoder) { fatalError("made in code") }

    func show(_ inputs: RoomInputs, pixel: CGFloat, rate: Double) {
        self.inputs = inputs
        world.inputs = inputs
        if pixel != self.pixel {
            self.pixel = pixel
            setNeedsLayout()
        }
        if rate != self.rate || (rate > 0 && timer == nil) {
            self.rate = rate
            timer?.invalidate()
            timer = nil
            if rate > 0 {
                let timer = Timer(timeInterval: 1 / rate, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.tick() }
                }
                timer.tolerance = 0.2 / rate
                RunLoop.main.add(timer, forMode: .common)
                self.timer = timer
            }
        }
        paint()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.height > 0 else { return }
        let m = Self.margin
        let w = Int((bounds.width / pixel).rounded(.up)) + 2 * m
        let h = Int((bounds.height / pixel).rounded(.up)) + 2 * m
        world.resize(RoomLayout(width: w, height: h))
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        picture.frame = CGRect(x: -CGFloat(m) * pixel, y: -CGFloat(m) * pixel, width: CGFloat(w) * pixel, height: CGFloat(h) * pixel)
        CATransaction.commit()
        paint()
    }

    private func tick() {
        world.step(Date.now.timeIntervalSinceReferenceDate)
        paint()
    }

    private func paint() {
        guard let layout = world.layout else { return }
        // the look picked from the previews: the flat midnight room, the clock as a Japanese poster sets it
        let canvas = RoomPainter(layout: layout, style: RoomView.style, face: RoomView.face)
            .paint(world, inputs, time: Date.now.timeIntervalSinceReferenceDate)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        picture.contents = canvas.image
        CATransaction.commit()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }
}
