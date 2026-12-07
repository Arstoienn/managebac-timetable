import SwiftUI

/* Glassmorphism's backdrop: Wrapped ’26's art behind the page.

   Wrapped's art is one idea, made in After Effects with Colorama: a soft,
   blurred field of light run through a ramp of eight colours, so the faint
   edge of the light is a dark halo that melts into the ground and its
   brightest core climbs to mint or gold, like a thermal image or a contour
   map with blurred bands. Here the light is two soft pools, each a little
   rippled so its bands drift slowly in towards the middle, breathing over
   five and a half seconds as Wrapped's loop does: one hanging over the top
   of the screen and one rising from a bottom corner. The middle of the
   screen is left dark, as Wrapped leaves it, and the words go there.

   Each pool is drawn as a radial gradient whose stops are the ramp read
   along its radius, worked out afresh each frame (thirty a second); the
   two are laid together lightest-wins, as two fields of light would add up.
   Over it all goes Wrapped's grain: fine monochrome noise, overlaid, rolled
   again twelve times a second. With Reduce Motion, all of it holds still. */
struct WrappedField: View {
    enum Kind {
        /// The page: a pool over the top and one rising from the bottom right.
        case page
        /// Setup, Settings and the look question: a pool rising from the bottom, and faint glows in the top corners.
        case question
        /// A small picture of the look: one pool, low in the middle.
        case swatch
    }

    let key: WrappedKey
    var kind = Kind.page
    var grain = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let time = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            Canvas { gc, size in
                gc.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Wrapped.ground))
                gc.blendMode = .lighten
                if kind == .question {
                    // the words of a question start at the top, so the art keeps to the bottom and
                    // the top has only Wrapped's corner glows, faint enough to read over
                    let reach = min(size.width, size.height * 0.46) * 0.9
                    for corner in [CGPoint(x: 0, y: 0), CGPoint(x: size.width, y: 0)] {
                        gc.fill(Path(ellipseIn: CGRect(x: corner.x - reach, y: corner.y - reach, width: reach * 2, height: reach * 2)),
                                with: .radialGradient(Gradient(colors: [key.cornerGlow, Wrapped.ground]), center: corner,
                                                      startRadius: 0, endRadius: reach))
                    }
                }
                for pool in pools(in: size, at: time) {
                    let reach = pool.spread * 2
                    let circle = CGRect(x: pool.center.x - reach, y: pool.center.y - reach, width: reach * 2, height: reach * 2)
                    gc.fill(Path(ellipseIn: circle),
                            with: .radialGradient(gradient(pool, at: time), center: pool.center,
                                                  startRadius: 0, endRadius: reach))
                }
            }
        }
        .overlay {
            if grain { Grain() }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// One pool of light: where it is, how far it spreads, and the scale its ripples are measured on.
    private struct Pool {
        var center: CGPoint
        var spread: Double
        var scale: Double
    }

    /* Where the pools are, for a screen of this size. Their size goes by the
       screen's width, but no more than a phone's worth of it for each 874
       points of height, so on an iPad or a Mac window they keep to the
       edges and the corner rather than filling the middle. */
    private func pools(in size: CGSize, at time: Double) -> [Pool] {
        let w = size.width, h = size.height
        let breath = sin(time * 2 * .pi / 5.4)
        switch kind {
        case .page:
            let base = min(w, h * 0.46)
            return [Pool(center: CGPoint(x: w / 2, y: -0.22 * base), spread: 0.46 * base * (1 + 0.05 * breath), scale: base),
                    Pool(center: CGPoint(x: w + 0.05 * base, y: h + 0.22 * base), spread: 0.62 * base * (1 - 0.04 * breath), scale: base)]
        case .question:
            let base = min(w, h * 0.46)
            // low and small: the boxes of Settings scroll over it, and their words stay readable
            return [Pool(center: CGPoint(x: w / 2, y: h + 0.25 * base), spread: 0.45 * base * (1 - 0.05 * breath), scale: base)]
        case .swatch:
            return [Pool(center: CGPoint(x: w / 2, y: h * 0.62), spread: 0.55 * w * (1 + 0.06 * breath), scale: w)]
        }
    }

    /// The ramp read out along a pool's radius, from its core to where it has faded into the ground.
    private func gradient(_ pool: Pool, at time: Double) -> Gradient {
        key.pool(spread: pool.spread, scale: pool.scale, time: time)
    }
}

/// Wrapped's grain (WrappedGrain), rolled again twelve times a second.
private struct Grain: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 12, paused: reduceMotion)) { context in
            let tiles = WrappedGrain.tiles
            if !tiles.isEmpty {
                Image(decorative: tiles[Int(context.date.timeIntervalSinceReferenceDate * 12) % tiles.count], scale: 2)
                    .resizable(resizingMode: .tile)
            }
        }
        .blendMode(.overlay)
        .opacity(0.4)
    }
}
