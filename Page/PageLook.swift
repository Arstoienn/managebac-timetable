import SwiftUI

/* The page's look, asked the first time the app is opened and changed in
   Settings after that.

   Pixel is the page as it always was: the weather outside painted as pixel
   art, with Liquid Glass boxes over it.

   Glassmorphism is Spotify Wrapped ’26 in glass. Its colours, type and
   background are the ones measured frame by frame from a Wrapped ’26
   recording (the unofficial "Wrapped ’26 Study",
   github.com/Dhaiwat10/spotify-wrapped-design-language), and it keeps to
   Wrapped's rules:
   - one near-black ground, #1C1C1C, and nothing lighter behind words;
   - one key colour for every word and number on the page — lilac, coral or
     lime, picked in Settings — and white only for the controls and for the
     one class that is on;
   - a wide, heavy face for names and numbers and a light one for the words
     between them ("Physics HL ends in 23 min"). Spotify's own face isn't to
     be had; SF Pro's expanded width at its heaviest is the near one;
   - the colour in the art, at the top and bottom of the screen and never in
     the middle, with grain over it (`WrappedField`).
   Wrapped's own controls are flat. Here the boxes are frosted glass, and the
   art glows through them as they scroll over it.

   The widgets and the Live Activity take the look too, still, with the art
   in one corner (WrappedCorner); the colours they share with the page are
   in Shared/WrappedLook.swift. The Apple Watch and the iPad's idle room
   stay pixel art. */
enum PageLook: String, CaseIterable, Identifiable {
    case pixel, glassmorphism

    var id: Self { self }

    var title: String {
        switch self {
        case .pixel: "Pixel"
        case .glassmorphism: "Glassmorphism"
        }
    }

    var detail: String {
        switch self {
        case .pixel: "The sky, as it was"
        case .glassmorphism: "Wrapped ’26, in glass"
        }
    }

    static let key = "look"
    /// Whether the look has been asked for: in setup, or once on opening
    /// for those who set up before there was a choice.
    static let askedKey = "lookAsked"
}

// MARK: - The look, on the page

/// The look in use, and its key colour, for the page's parts to draw themselves in.
struct PageStyle: Equatable {
    var look = PageLook.pixel
    var key = WrappedKey.lilac

    var isGlass: Bool { look == .glassmorphism }
    var keyColor: Color { key.color }

    /// A colour of the pixel look, or, under Glassmorphism, the key that every word is in.
    func tint(_ color: Color) -> Color { isGlass ? keyColor : color }
}

extension EnvironmentValues {
    @Entry var pageStyle = PageStyle()
}

extension View {
    /// A box on the page: Liquid Glass, tinted, in the pixel look; frosted
    /// glass with a hairline round it under Glassmorphism.
    func box(tint: Color? = nil, cornerRadius: CGFloat = 28) -> some View {
        modifier(BoxSurface(tint: tint, cornerRadius: cornerRadius))
    }

    /// A box's title: in capitals and its colour in the pixel look; under
    /// Glassmorphism, light, wide and spaced, in the key, with no symbol.
    func boxTitle(_ tint: Color) -> some View {
        modifier(BoxTitle(tint: tint))
    }

    /// Under Glassmorphism, every word and control in the key; the pixel look as it was.
    func keyInk() -> some View {
        modifier(KeyInk())
    }

    /// Under Glassmorphism, the boxes' words in white, so the key is left to the clock,
    /// the date, the day picked and the boxes' titles; in the pixel look, nothing.
    func whiteInk() -> some View {
        modifier(WhiteInk())
    }

    /// Glassmorphism's frosted glass in a capsule, for a pill or a round button over the art.
    func glassPill() -> some View {
        background {
            Capsule().fill(.ultraThinMaterial)
                .overlay { Capsule().fill(.white.opacity(0.055)) }
        }
        .overlay { Capsule().strokeBorder(.white.opacity(0.1), lineWidth: 1) }
    }

    /// Names and numbers: as given in the pixel look, and wide and heavy under Glassmorphism.
    func display(_ font: Font) -> some View {
        modifier(DisplayFont(font: font))
    }
}

/* How round a box is drawn in the look. Under Glassmorphism every box is
   28 points round on Apple's continuous corner (the squircle, whose curve
   eases in rather than starting at once as a circle's arc does), and what
   sits inside one is rounded concentrically: its radius is the box's less
   the gap between them, so the two curves run parallel. */
extension PageStyle {
    static let glassRadius: CGFloat = 28

    func boxRadius(_ pixel: CGFloat) -> CGFloat { isGlass ? Self.glassRadius : pixel }

    /// The radius of a shape inset `gap` points inside a box, so its corner follows the box's.
    func innerRadius(_ pixel: CGFloat, gap: CGFloat) -> CGFloat {
        isGlass ? max(0, Self.glassRadius - gap) : pixel
    }
}

private struct BoxSurface: ViewModifier {
    let tint: Color?
    let cornerRadius: CGFloat
    @Environment(\.pageStyle) private var style

    func body(content: Content) -> some View {
        if style.isGlass {
            let shape = RoundedRectangle(cornerRadius: style.boxRadius(cornerRadius), style: .continuous)
            // the frost alone, with no white over it: over the dark it is about Wrapped's own
            // raised grey, and over the art the colour comes through
            content
                .background { shape.fill(.ultraThinMaterial) }
                .overlay { shape.strokeBorder(.white.opacity(0.1), lineWidth: 1) }
        } else {
            content.glassEffect(.regular.tint(tint), in: .rect(cornerRadius: cornerRadius))
        }
    }
}

private struct BoxTitle: ViewModifier {
    let tint: Color
    @Environment(\.pageStyle) private var style

    func body(content: Content) -> some View {
        if style.isGlass {
            content
                .labelStyle(.titleOnly)
                .font(.light(boxTitleStyle))
                .tracking(0.6)
                .foregroundStyle(style.keyColor)
        } else {
            content
                .font(.boxTitle)
                .textCase(.uppercase)
                .foregroundStyle(tint)
        }
    }

    private var boxTitleStyle: Font.TextStyle {
        #if os(macOS)
        .callout
        #else
        .footnote
        #endif
    }
}

private struct KeyInk: ViewModifier {
    @Environment(\.pageStyle) private var style

    func body(content: Content) -> some View {
        if style.isGlass {
            content
                .foregroundStyle(style.keyColor)
                .tint(style.keyColor)
        } else {
            content
        }
    }
}

private struct WhiteInk: ViewModifier {
    @Environment(\.pageStyle) private var style

    func body(content: Content) -> some View {
        if style.isGlass {
            content.foregroundStyle(.white)
        } else {
            content
        }
    }
}

private struct DisplayFont: ViewModifier {
    let font: Font
    @Environment(\.pageStyle) private var style

    func body(content: Content) -> some View {
        content.font(style.isGlass ? font.weight(.black).width(.expanded) : font)
    }
}

/// Wrapped's rule between the rows of a list: a hairline in the key.
struct KeyRule: View {
    @Environment(\.pageStyle) private var style

    var body: some View {
        Rectangle()
            .fill(style.keyColor.opacity(0.35))
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

/// Wrapped's timer line: white, thin, filling from the left as the time runs.
struct TimerLine: View {
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.18))
                Capsule().fill(.white)
                    .frame(width: geo.size.width * min(1, max(0, progress)))
            }
        }
        .frame(height: 3)
        .accessibilityHidden(true)
    }
}

// MARK: - Choosing it

/* The two looks side by side, each a small picture of itself, ringed when
   it is the one; and under Glassmorphism, its three key colours. The same
   in setup, in the question asked once on opening, and in Settings. */
struct LookChoice: View {
    @AppStorage(PageLook.key) private var look = PageLook.pixel
    @AppStorage(WrappedKey.key) private var key = WrappedKey.lilac

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                ForEach(PageLook.allCases) { option in
                    tile(option)
                }
            }
            if look == .glassmorphism {
                KeyPicker(selection: $key)
                    .transition(.opacity)
            }
        }
    }

    private func tile(_ option: PageLook) -> some View {
        let chosen = option == look
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return Button {
            withAnimation(.snappy) { look = option }
        } label: {
            VStack(spacing: 8) {
                LookSwatch(look: option, key: key)
                    .frame(height: 96)
                    .clipShape(.rect(cornerRadius: 8, style: .continuous))
                Text(option.title)
                    .font(option == .glassmorphism ? .heavy(.subheadline) : .subheadline.weight(.bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(option.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(10)
            .frame(maxWidth: .infinity)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .background(.ultraThinMaterial, in: shape)
        .overlay {
            shape.strokeBorder(chosen ? (look == .glassmorphism ? key.color : Color.accentColor) : Color.primary.opacity(0.14),
                               lineWidth: chosen ? 2.5 : 1)
        }
        .accessibilityLabel("\(option.title), \(option.detail)")
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// Glassmorphism's key colour: lilac, coral or lime, each a dot of itself.
struct KeyPicker: View {
    @Binding var selection: WrappedKey

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Key colour")
                .font(.light(.footnote))
                .tracking(0.6)
                .foregroundStyle(.secondary)
            HStack(spacing: 18) {
                ForEach(WrappedKey.allCases) { key in
                    let chosen = key == selection
                    Button {
                        withAnimation(.snappy) { selection = key }
                    } label: {
                        VStack(spacing: 6) {
                            Circle()
                                .fill(key.color)
                                .frame(width: 30, height: 30)
                                .padding(4)
                                .overlay {
                                    Circle().strokeBorder(.white, lineWidth: 2).opacity(chosen ? 1 : 0)
                                }
                            Text(key.title)
                                .font(chosen ? .heavy(.caption) : .light(.caption))
                                .foregroundStyle(key.color)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(key.title)
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A small picture of a look: a pixel sky painted once, or the Wrapped art moving.
private struct LookSwatch: View {
    let look: PageLook
    let key: WrappedKey
    /// A partly cloudy afternoon, painted once.
    @State private var sky: CGImage?

    var body: some View {
        switch look {
        case .pixel:
            Group {
                if let sky {
                    Image(decorative: sky, scale: 1)
                        .interpolation(.none)
                        .resizable()
                } else {
                    Color(red: 0.36, green: 0.6, blue: 0.86)
                }
            }
            .task {
                guard sky == nil else { return }
                sky = SkyPainter(scene: SkyScene(sky: .partlyCloudy, phase: .day, wind: 12),
                                 width: 48, height: 40, bodyX: 36, bodyY: 10, cloudTop: 6, still: true)
                    .paint(at: 120).image
            }
        case .glassmorphism:
            WrappedField(key: key, kind: .swatch)
        }
    }
}

/* The question, asked once on opening by those who set up before there was
   a choice of look. New people are asked it in setup instead. */
struct LookQuestion: View {
    let done: () -> Void
    @AppStorage(PageLook.key) private var look = PageLook.pixel
    @AppStorage(WrappedKey.key) private var key = WrappedKey.lilac

    var body: some View {
        let style = PageStyle(look: look, key: key)
        VStack(alignment: .leading, spacing: 10) {
            Text("New: pick a look")
                .font(.light(.footnote))
                .tracking(0.6)
                .foregroundStyle(.secondary)
            Text("Which look is yours?")
                .display(.largeTitle.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
            Text("You can change it any time in Settings.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.bottom, 10)
            LookChoice()
            Spacer(minLength: 20)
            Button(action: done) {
                Text("Done")
                    .font(.headline)
                    .foregroundStyle(Wrapped.onKey)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(.white, in: .capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
        }
        .padding(24)
        .frame(maxWidth: 620, maxHeight: .infinity, alignment: .topLeading)
        .frame(maxWidth: .infinity)
        .foregroundStyle(style.isGlass ? style.keyColor : .primary)
        .background { LookBackdrop(style: style).ignoresSafeArea() }
        .environment(\.pageStyle, style)
        .preferredColorScheme(.dark)
    }
}

/// Behind setup and the look question: a clear night as pixel art, or Wrapped's art.
struct LookBackdrop: View {
    let style: PageStyle

    var body: some View {
        if style.isGlass {
            WrappedField(key: style.key, kind: .question)
        } else {
            GeometryReader { proxy in
                // a clear night: nothing drifts behind the questions, white reads over all
                // of it, and the moon sits low on the right, clear of the words
                PixelSky(scene: SkyScene(sky: .clear, phase: .night, wind: 0),
                         window: CGRect(x: 0, y: proxy.size.height - 232, width: proxy.size.width, height: 96))
            }
        }
    }
}
