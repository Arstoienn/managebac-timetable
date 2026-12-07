import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/* Glassmorphism's day: the classes down a line, a dot to each, and the
   breaks branching off it. A class taught for two periods running is one
   stop. Everything keeps to three columns — the line, the names and what
   is under them, and the times against the right-hand edge with the
   homework under them — and every class's name is drawn to the same
   length at the same height, widened from side to side to fill it
   (NameFit). */
struct GlassTimeline: View {
    let line: [Segment]
    let live: Bool
    let now: Date
    @ScaledMetric(relativeTo: .title3) private var nameLength: CGFloat = NameFit.length
    @State private var width: CGFloat = 0
    @Environment(\.pageStyle) private var style

    /// The column the line and its dots run down, and the gap after it.
    static let gutter: CGFloat = 28
    static let gap: CGFloat = 12
    /// Room left at the right for the times.
    private static let timeColumn: CGFloat = 64

    /// A stop on the line: a class, as many periods of it as run back to back, or a break.
    struct Stop: Identifiable {
        let id: Int
        let segments: [Segment]
        var first: Segment { segments[0] }
        var start: Int { first.start }
        var end: Int { segments[segments.count - 1].end }
        var isLesson: Bool { first.isLesson }
    }

    static func stops(_ line: [Segment]) -> [Stop] {
        var stops: [Stop] = []
        for (index, segment) in line.enumerated() {
            if let last = stops.last, last.isLesson, segment.isLesson, same(last.segments[last.segments.count - 1], segment) {
                stops[stops.count - 1] = Stop(id: last.id, segments: last.segments + [segment])
            } else {
                stops.append(Stop(id: index, segments: [segment]))
            }
        }
        return stops
    }

    /// The same class again: the same subjects in the same rooms.
    private static func same(_ a: Segment, _ b: Segment) -> Bool {
        a.lessons.map(\.subject) == b.lessons.map(\.subject) && a.lessons.map(\.rooms) == b.lessons.map(\.rooms)
    }

    var body: some View {
        let cal = Timetable.calendar
        let minute = Double(cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now))
            + Double(cal.component(.second, from: now)) / 60
        let stops = Self.stops(line)
        let lessons = stops.filter(\.isLesson)
        // the full dot: the class on now, or the next; on any other day, its first
        let marked = lessons.first { !live || minute < Double($0.end) }?.id
        let length = width > 0 ? max(80, min(nameLength, width - 24 - Self.gutter - Self.gap - Self.timeColumn)) : nameLength
        VStack(alignment: .leading, spacing: 0) {
            if line.isEmpty {
                Text("Nothing on this day.")
                    .foregroundStyle(.secondary)
                    .padding()
            }
            ForEach(stops) { stop in
                if stop.isLesson {
                    let isNow = live && Double(stop.start) <= minute && minute < Double(stop.end)
                    TimelineClass(stop: stop, isNow: isNow, isDone: live && minute >= Double(stop.end),
                                  marked: stop.id == marked, showsStaff: stop.id == lessons.first?.id,
                                  minutesLeft: Int((Double(stop.end) - minute).rounded(.up)),
                                  progress: isNow ? (minute - Double(stop.start)) / Double(stop.end - stop.start) : 0,
                                  nameLength: length)
                } else {
                    TimelineBreak(segment: stop.first)
                        .opacity(live && minute >= Double(stop.end) ? 0.45 : 1)
                }
            }
        }
        .padding(.horizontal, 12)
        // the line, from dot to dot, stopping short of each
        .backgroundPreferenceValue(DotKey.self) { dots in
            GeometryReader { geo in
                let frames = dots.map { geo[$0] }
                Path { path in
                    for (upper, lower) in zip(frames, frames.dropFirst()) {
                        path.move(to: CGPoint(x: upper.midX, y: upper.maxY + 3))
                        path.addLine(to: CGPoint(x: lower.midX, y: lower.minY - 3))
                    }
                }
                .stroke(style.keyColor.opacity(0.4), lineWidth: 2)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

/// Where each class's dot is, for the line between them.
private struct DotKey: PreferenceKey {
    static let defaultValue: [Anchor<CGRect>] = []
    static func reduce(value: inout [Anchor<CGRect>], nextValue: () -> [Anchor<CGRect>]) {
        value += nextValue()
    }
}

extension VerticalAlignment {
    /// The middle of a class's name, which its dot is set on.
    private enum NameMiddle: AlignmentID {
        static func defaultValue(in d: ViewDimensions) -> CGFloat { d[VerticalAlignment.center] }
    }
    static let nameMiddle = VerticalAlignment(NameMiddle.self)
}

/* A class on the line: its dot, its name at the shared length with the
   time at the far end, and under them its room (and, the day's first
   class, its teacher) with its homework under the time. Tapped, it shows
   where it is in the 3D school; its homework count, or holding it, shows
   the homework. */
private struct TimelineClass: View {
    let stop: GlassTimeline.Stop
    let isNow: Bool
    let isDone: Bool
    let marked: Bool
    let showsStaff: Bool
    let minutesLeft: Int
    let progress: Double
    let nameLength: CGFloat
    @State private var showsHomework = false
    @State private var showsSchool = false
    @Environment(\.pageStyle) private var style

    var body: some View {
        let segment = stop.first
        let lessons = segment.lessons
        let mapped = !segment.schoolRooms.isEmpty
        Button {
            // where it is in school; a class off the school's map shows its homework instead
            if mapped { showsSchool = true } else { showsHomework = true }
        } label: {
            HStack(alignment: .nameMiddle, spacing: GlassTimeline.gap) {
                Circle()
                    .fill(marked ? style.keyColor : Color.clear)
                    .overlay { Circle().strokeBorder(style.keyColor, lineWidth: 2) }
                    .frame(width: 12, height: 12)
                    .anchorPreference(key: DotKey.self, value: .bounds) { [$0] }
                    .frame(width: GlassTimeline.gutter)
                VStack(alignment: .leading, spacing: 5) {
                    if let first = lessons.first {
                        HStack(alignment: .center, spacing: 10) {
                            FittedName(name: first.name, length: nameLength)
                            Spacer(minLength: 0)
                            Text(isNow ? "\(minutesLeft) min" : Timetable.hhmm(stop.start))
                                .font(.light(.subheadline))
                                .monospacedDigit()
                                .lineLimit(1)
                        }
                        .alignmentGuide(.nameMiddle) { $0[VerticalAlignment.center] }
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            details(first)
                            Spacer(minLength: 0)
                            Button {
                                showsHomework = true
                            } label: {
                                HomeworkBadge(segment: segment, tint: .white)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    // a block of options: each of the others under the first, on the same length
                    ForEach(Array(lessons.dropFirst().enumerated()), id: \.offset) { _, lesson in
                        FittedName(name: lesson.name, length: nameLength)
                            .padding(.top, 6)
                        details(lesson)
                    }
                    if isNow {
                        TimerLine(progress: progress)
                            .padding(.top, 6)
                    }
                }
            }
            .padding(.vertical, 10)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .opacity(isDone ? 0.45 : 1)
        // held, either: its homework, or where it is
        .contextMenu {
            Button {
                showsHomework = true
            } label: {
                Label("Homework", systemImage: "checklist")
            }
            if mapped {
                Button {
                    showsSchool = true
                } label: {
                    Label("Where it is in school", systemImage: "building.2")
                }
            }
        }
        .popover(isPresented: $showsHomework) {
            HomeworkList(segment: segment, now: .now)
        }
        .accessibilityHint(mapped ? "Shows where it is in school" : "Shows its homework")
        .sheet(isPresented: $showsSchool) {
            SchoolView(rooms: segment.schoolRooms, tint: style.keyColor)
        }
    }

    /// The room, and on the day's first class the teacher, in the light grey under a name.
    @ViewBuilder
    private func details(_ lesson: Lesson) -> some View {
        let staff = showsStaff ? lesson.staff.joined(separator: ", ") : ""
        let words = [lesson.room, staff].filter { !$0.isEmpty }
        if !words.isEmpty {
            Text(words.joined(separator: " · "))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

/// A break, on a small branch curling off the line, on a pill tinted in the key where the names start.
private struct TimelineBreak: View {
    let segment: Segment
    @Environment(\.pageStyle) private var style

    var body: some View {
        HStack(spacing: GlassTimeline.gap) {
            Color.clear
                .frame(width: GlassTimeline.gutter, height: 1)
            Text("\(segment.title) · \(segment.minutes) min")
                .font(.light(.footnote))
                .foregroundStyle(style.keyColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(style.keyColor.opacity(0.16), in: .capsule)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 7)
        .background(alignment: .leading) {
            Branch()
                .stroke(style.keyColor.opacity(0.4), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .frame(width: GlassTimeline.gutter / 2 + GlassTimeline.gap - 5)
                .padding(.leading, GlassTimeline.gutter / 2)
        }
        .accessibilityElement(children: .combine)
    }
}

/// From the line at the left edge, down and round to the right, ending level with the middle.
private struct Branch: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = min(9, rect.width - 2, rect.midY)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY - radius - 2))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.midY - radius))
        path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.midY), control: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

/* A class's name drawn to the shared length (NameFit): every name at the
   one height, widened or narrowed only from side to side, never made
   taller or shorter, until it ends exactly at the length. */
struct FittedName: View {
    let name: String
    let length: CGFloat
    /// How long the name is drawn before it is stretched, as it lays out.
    @State private var natural: CGFloat = 0

    var body: some View {
        let fit = NameFit.fit(name, length: length)
        Text(name)
            .font(.system(size: fit.size, weight: fit.weight.font).width(Font.Width(fit.width)))
            .lineLimit(1)
            .fixedSize()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { natural = $0 }
            .scaleEffect(x: natural > 0 ? length / natural : fit.stretch, y: 1, anchor: .leading)
            .frame(width: length, alignment: .leading)
    }
}

/* Every class's name to the one length and the one height, as Apple Music
   sets its titles. All are set at one size. A short name takes SF Pro at
   its heaviest and widest, past Expanded, and is then pulled wider still,
   side to side only, to fill the length; a long one is set lighter, its
   letters narrowed until it fits, and only if the narrowest letters are
   still too long is it pressed in from the sides. Each is worked out
   once, by setting the name in the face. */
@MainActor
enum NameFit {
    #if os(macOS)
    static let length: CGFloat = 119
    #else
    static let length: CGFloat = 105
    #endif

    /// The one size every name is set at, for the standard length.
    private static let size: CGFloat = 24

    /// SF Pro's width from its narrowest to its widest; Expanded is 0.2.
    private static let narrowest: CGFloat = -0.5
    private static let widest: CGFloat = 0.3

    enum Weight {
        case black, heavy, bold, semibold, medium

        var font: Font.Weight {
            switch self {
            case .black: .black
            case .heavy: .heavy
            case .bold: .bold
            case .semibold: .semibold
            case .medium: .medium
            }
        }

        #if os(macOS)
        var platform: NSFont.Weight {
            switch self {
            case .black: .black
            case .heavy: .heavy
            case .bold: .bold
            case .semibold: .semibold
            case .medium: .medium
            }
        }
        #else
        var platform: UIFont.Weight {
            switch self {
            case .black: .black
            case .heavy: .heavy
            case .bold: .bold
            case .semibold: .semibold
            case .medium: .medium
            }
        }
        #endif
    }

    struct Fit {
        let size: CGFloat
        let weight: Weight
        /// SF Pro's own width for its letters.
        let width: CGFloat
        /// How far it is then pulled (over 1) or pressed (under 1) from the sides.
        let stretch: CGFloat
    }

    /// The weight for a name of this many letters: TOK black, Comp. Sc. semibold.
    static func weight(for name: String) -> Weight {
        switch name.count {
        case ...4: .black
        case ...6: .heavy
        case ...8: .bold
        case ...11: .semibold
        default: .medium
        }
    }

    private static var fits: [String: Fit] = [:]

    static func fit(_ name: String, length: CGFloat) -> Fit {
        let key = "\(name)|\(Int(length))"
        if let fit = fits[key] { return fit }
        let weight = weight(for: name)
        let size = Self.size * length / Self.length
        var width = widest
        var measured = measure(name, size: size, weight: weight, width: widest)
        if measured > length {
            // too long even before stretching: narrow the letters until it fits
            var low = narrowest, high = widest
            for _ in 0..<14 {
                let middle = (low + high) / 2
                if measure(name, size: size, weight: weight, width: middle) > length { high = middle } else { low = middle }
            }
            width = low
            measured = measure(name, size: size, weight: weight, width: width)
        }
        let fit = Fit(size: size, weight: weight, width: width, stretch: measured > 0 ? length / measured : 1)
        fits[key] = fit
        return fit
    }

    private static func measure(_ text: String, size: CGFloat, weight: Weight, width: CGFloat) -> CGFloat {
        #if os(macOS)
        let font = NSFont.systemFont(ofSize: size, weight: weight.platform, width: NSFont.Width(rawValue: width))
        #else
        let font = UIFont.systemFont(ofSize: size, weight: weight.platform, width: UIFont.Width(rawValue: width))
        #endif
        return NSAttributedString(string: text, attributes: [.font: font]).size().width
    }
}
