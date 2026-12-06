import SwiftUI

/* The 3D school's gestures, made to work as Apple Maps' do.

   On iPhone and iPad, all one gesture, so fingers can come and go:
   - one finger drags the ground along under it, and when it lets go
     moving, the school glides on and slows;
   - two fingers move it as they go, zoom round the spot between them
     once they've clearly spread or closed, and turn it once they've
     clearly twisted, so a two-finger drag doesn't wobble;
   - two fingers side by side, dragged up or down together, tilt it;
   - a double tap zooms in on the spot by 2, a tap with two fingers out by 2;
   - a double tap that holds, then drags, zooms: up in, down out;
   - touching it stops whatever it was doing by itself.

   On the Mac: drag to move it, pinch or a mouse's wheel to zoom, twist on
   the trackpad to turn it, two fingers on the trackpad to move it, double-
   click to zoom in and Option-double-click to zoom out. Maps tilts with a
   slider there; here Option-drag tilts (up and down) and turns (across). */

#if os(iOS)
import UIKit
import UIKit.UIGestureRecognizerSubclass

struct SchoolGestures: UIViewRepresentable {
    let stage: SchoolStage

    func makeUIView(context: Context) -> Surface { Surface(stage: stage) }

    func updateUIView(_ view: Surface, context: Context) {
        view.stage = stage
    }

    final class Surface: UIView, UIGestureRecognizerDelegate {
        var stage: SchoolStage {
            didSet { fingers.stage = stage }
        }
        private let fingers: Fingers

        init(stage: SchoolStage) {
            self.stage = stage
            fingers = Fingers(stage: stage)
            super.init(frame: .zero)
            backgroundColor = .clear
            isMultipleTouchEnabled = true
            fingers.delegate = self
            addGestureRecognizer(fingers)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        // the sheet's own swipe down waits for the school's gestures, so
        // moving the school never drags the sheet with it
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            guard let view = other.view, view !== self else { return false }
            return isDescendant(of: view)
        }
    }

    /// Every finger on the school, followed as one gesture from the first
    /// touch to the last lift, so fingers can come and go as they do in
    /// Maps: a second finger joins a drag and pinches, lifting one goes on
    /// dragging with the other.
    final class Fingers: UIGestureRecognizer {
        var stage: SchoolStage

        init(stage: SchoolStage) {
            self.stage = stage
            super.init(target: nil, action: nil)
        }

        private enum Mode { case waiting, drag, deciding, pinch, tilt, oneFingerZoom }
        private var mode = Mode.waiting

        /// The fingers that count, the first two down, and where they were
        /// at the last step.
        private var touches: [UITouch] = []
        private var last: [CGPoint] = []

        /// The gesture so far: when and where it started, the most fingers
        /// down at once, and whether it follows a tap.
        private var downTime: CFTimeInterval = 0
        private var downSpot = CGPoint.zero
        private var most = 0
        private var afterTap = false
        private var lastTap: (time: CFTimeInterval, spot: CGPoint)?

        /// Two fingers: where they were when the second came down, and how
        /// far they've twisted and stretched before turning and zooming start.
        private var pairStart = (CGPoint.zero, CGPoint.zero)
        private var twist: CGFloat = 0
        private var stretch: CGFloat = 0
        private var turning = false
        private var zooming = false

        /// Where the drag was lately, for the glide when it lets go.
        private var trail: [(time: CFTimeInterval, spot: CGPoint)] = []

        override func touchesBegan(_ new: Set<UITouch>, with event: UIEvent) {
            let now = CACurrentMediaTime()
            if touches.isEmpty {
                stage.halt()
                mode = .waiting
                most = 0
                downTime = now
                downSpot = new.first!.location(in: view)
                afterTap = lastTap.map { now - $0.time < 0.3 && Self.gap($0.spot, downSpot) < 40 } ?? false
            }
            for touch in new {
                if touches.count < 2 { touches.append(touch) } else { ignore(touch, for: event) }
            }
            most = max(most, touches.count)
            regroup()
        }

        override func touchesMoved(_ moved: Set<UITouch>, with event: UIEvent) {
            let now = CACurrentMediaTime()
            let points = touches.map { $0.location(in: view) }
            guard !points.isEmpty, points.count == last.count else { return }

            switch mode {
            case .waiting:
                guard Self.gap(points[0], downSpot) > 8 else { return }
                // a tap then a touch that drags zooms; otherwise it's a drag
                mode = afterTap ? .oneFingerZoom : .drag
                last = [downSpot]
                start()
            case .deciding:
                guard points.count == 2 else { return }
                let moved = max(Self.gap(points[0], pairStart.0), Self.gap(points[1], pairStart.1))
                guard moved > 10 else { return }
                mode = Self.tilts(points[0], points[1], from: pairStart.0, pairStart.1) ? .tilt : .pinch
                last = [pairStart.0, pairStart.1]
                start()
            default:
                break
            }

            switch mode {
            case .drag:
                stage.pan(from: last[0], to: points[0])
                remember(points[0], at: now)
            case .oneFingerZoom:
                // up zooms in, down out, as Maps does
                stage.zoom(by: exp(Float(last[0].y - points[0].y) * 0.012), at: downSpot)
            case .pinch:
                pinch(from: last[0], last[1], to: points[0], points[1])
                remember(Self.middle(points[0], points[1]), at: now)
            case .tilt:
                let rise = Self.middle(points[0], points[1]).y - Self.middle(last[0], last[1]).y
                stage.lean(by: Float(rise) * 0.007)
            case .waiting, .deciding:
                break
            }
            last = points
            if state == .began { state = .changed }
        }

        override func touchesEnded(_ lifted: Set<UITouch>, with event: UIEvent) {
            lift(lifted, cancelled: false)
        }

        override func touchesCancelled(_ lifted: Set<UITouch>, with event: UIEvent) {
            lift(lifted, cancelled: true)
        }

        override func reset() {
            touches = []
            last = []
            trail = []
            mode = .waiting
        }

        /// Pans with the middle of the fingers, zooms round it as they
        /// spread, turns round it as they twist: zooming and turning only
        /// once the fingers have clearly stretched or twisted, so a two-
        /// finger drag doesn't wobble.
        private func pinch(from a0: CGPoint, _ b0: CGPoint, to a: CGPoint, _ b: CGPoint) {
            let middle = Self.middle(a, b)
            stage.pan(from: Self.middle(a0, b0), to: middle)

            let scale = Self.gap(a, b) / max(Self.gap(a0, b0), 1)
            if zooming {
                stage.zoom(by: Float(scale), at: middle)
            } else {
                stretch += log(scale)
                if abs(stretch) > 0.05 {
                    // catch up all at once, so the ground stays under the fingers
                    zooming = true
                    stage.zoom(by: Float(exp(stretch)), at: middle)
                }
            }

            var angle = atan2(b.y - a.y, b.x - a.x) - atan2(b0.y - a0.y, b0.x - a0.x)
            if angle > .pi { angle -= 2 * .pi } else if angle < -.pi { angle += 2 * .pi }
            if turning {
                stage.rotate(by: Float(angle), at: middle)
            } else {
                twist += angle
                if abs(twist) > 0.2 {
                    // only what's past the first twist, so it starts turning smoothly
                    turning = true
                    stage.rotate(by: Float(twist - (twist > 0 ? 0.2 : -0.2)), at: middle)
                }
            }
        }

        private func lift(_ lifted: Set<UITouch>, cancelled: Bool) {
            let now = CACurrentMediaTime()
            touches.removeAll { lifted.contains($0) }
            if !touches.isEmpty {
                // one of two fingers lifted: go on dragging with the other,
                // or, before anything moved, wait to see what it does
                regroup()
                if state == .began || state == .changed {
                    mode = .drag
                } else {
                    mode = .waiting
                    downSpot = last[0]
                }
                return
            }

            guard state == .began || state == .changed else {
                // nothing moved: a tap
                if !cancelled { tapped(at: now) }
                state = .failed
                return
            }
            if !cancelled && mode == .drag, let end = trail.last, now - end.time < 0.06,
               let first = trail.first(where: { end.time - $0.time < 0.1 }), end.time > first.time {
                let dt = CGFloat(end.time - first.time)
                stage.fling(from: end.spot, velocity: CGPoint(x: (end.spot.x - first.spot.x) / dt,
                                                              y: (end.spot.y - first.spot.y) / dt))
            }
            lastTap = nil
            state = cancelled ? .cancelled : .ended
        }

        private func tapped(at now: CFTimeInterval) {
            if most == 2 {
                // a tap with two fingers zooms out round them
                if now - downTime < 0.4 { stage.zoomSmoothly(by: 0.5, at: Self.middle(pairStart.0, pairStart.1)) }
                lastTap = nil
            } else if afterTap && now - downTime < 0.3 {
                // the second of a double tap zooms in on it
                stage.zoomSmoothly(by: 2, at: downSpot)
                lastTap = nil
            } else {
                lastTap = (now, downSpot)
            }
        }

        /// Starts over from where the fingers are now, when one comes or goes,
        /// so the school doesn't jump.
        private func regroup() {
            last = touches.map { $0.location(in: view) }
            trail = []
            if touches.count == 2 {
                pairStart = (last[0], last[1])
                twist = 0
                stretch = 0
                turning = false
                zooming = false
                mode = .deciding
            }
        }

        private func start() {
            if state == .possible { state = .began }
        }

        private func remember(_ spot: CGPoint, at time: CFTimeInterval) {
            trail.append((time, spot))
            trail.removeAll { time - $0.time > 0.15 }
        }

        /// Two fingers side by side, both moving up, or both down, without
        /// spreading: a tilt, as Maps tells it from a pinch or a twist.
        private static func tilts(_ a: CGPoint, _ b: CGPoint, from a0: CGPoint, _ b0: CGPoint) -> Bool {
            let da = CGPoint(x: a.x - a0.x, y: a.y - a0.y), db = CGPoint(x: b.x - b0.x, y: b.y - b0.y)
            let sideBySide = abs(b0.y - a0.y) < abs(b0.x - a0.x) * 1.2
            let together = da.y * db.y > 0
            let upright = abs(da.y + db.y) > abs(da.x + db.x) * 1.5
            let steady = abs(gap(a, b) - gap(a0, b0)) < max(gap(a0, b0) * 0.15, 12)
            return sideBySide && together && upright && steady
        }

        private static func middle(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
            CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        }

        private static func gap(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
            hypot(b.x - a.x, b.y - a.y)
        }
    }
}

#elseif os(macOS)
import AppKit

struct SchoolGestures: NSViewRepresentable {
    let stage: SchoolStage

    func makeNSView(context: Context) -> Surface { Surface(stage: stage) }

    func updateNSView(_ view: Surface, context: Context) {
        view.stage = stage
    }

    final class Surface: NSView {
        var stage: SchoolStage
        private var last = CGPoint.zero
        private var magnification: CGFloat = 0
        private var rotation: CGFloat = 0

        // top-left, as the stage counts the view
        override var isFlipped: Bool { true }

        init(stage: SchoolStage) {
            self.stage = stage
            super.init(frame: .zero)
            let double = NSClickGestureRecognizer(target: self, action: #selector(doubleClicked))
            double.numberOfClicksRequired = 2
            for g: NSGestureRecognizer in [
                NSPanGestureRecognizer(target: self, action: #selector(dragged)),
                NSMagnificationGestureRecognizer(target: self, action: #selector(pinched)),
                NSRotationGestureRecognizer(target: self, action: #selector(twisted)),
                double,
            ] { addGestureRecognizer(g) }
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func mouseDown(with event: NSEvent) {
            stage.halt()
            super.mouseDown(with: event)
        }

        @objc private func dragged(_ g: NSPanGestureRecognizer) {
            let p = g.location(in: self)
            let option = NSEvent.modifierFlags.contains(.option)
            switch g.state {
            case .began:
                stage.halt()
                let t = g.translation(in: self)
                last = CGPoint(x: p.x - t.x, y: p.y - t.y)
                fallthrough
            case .changed:
                if option {
                    stage.rotate(by: Float(p.x - last.x) * 0.008, at: nil)
                    stage.lean(by: Float(p.y - last.y) * 0.0055)
                } else {
                    stage.pan(from: last, to: p)
                }
                last = p
            case .ended:
                if !option { stage.fling(from: p, velocity: g.velocity(in: self)) }
            default:
                break
            }
        }

        @objc private func pinched(_ g: NSMagnificationGestureRecognizer) {
            switch g.state {
            case .began:
                stage.halt()
                magnification = 0
                fallthrough
            case .changed:
                stage.zoom(by: Float((1 + g.magnification) / (1 + magnification)), at: g.location(in: self))
                magnification = g.magnification
            default:
                break
            }
        }

        @objc private func twisted(_ g: NSRotationGestureRecognizer) {
            switch g.state {
            case .began:
                stage.halt()
                rotation = 0
                fallthrough
            case .changed:
                // AppKit counts anticlockwise; the school turns with the fingers
                stage.rotate(by: Float(rotation - g.rotation), at: g.location(in: self))
                rotation = g.rotation
            default:
                break
            }
        }

        @objc private func doubleClicked(_ g: NSClickGestureRecognizer) {
            let out = NSEvent.modifierFlags.contains(.option)
            stage.zoomSmoothly(by: out ? 0.5 : 2, at: g.location(in: self))
        }

        override func scrollWheel(with event: NSEvent) {
            stage.halt()
            let p = convert(event.locationInWindow, from: nil)
            if event.hasPreciseScrollingDeltas {
                // two fingers on a trackpad move it, as a drag does
                stage.pan(from: p, to: CGPoint(x: p.x + event.scrollingDeltaX, y: p.y + event.scrollingDeltaY))
            } else {
                // a mouse's wheel zooms
                stage.zoom(by: pow(1.15, Float(event.scrollingDeltaY)), at: p)
            }
        }
    }
}
#endif
