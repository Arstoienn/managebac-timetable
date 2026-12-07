import SwiftUI

/* What the phone and the Mac both put on the page: the date and the time,
   whose timetable it is with the weather beside it, the class that is on,
   the next holiday, the ten-day picker, and the day picked. Each lays them
   out in its own way — the phone in one column it can rearrange, the Mac in
   a window as wide as it is given — but the boxes are the same ones. */

// MARK: - Date and time

/// Today's date, and the time to the second.
struct DateHeader: View {
    var body: some View {
        // from midnight, so each tick lands on the second
        TimelineView(.periodic(from: Timetable.calendar.startOfDay(for: .now), by: 1)) { context in
            VStack(alignment: .leading, spacing: 0) {
                Text(context.date.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .font(.largeTitle.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(Timetable.clock(context.date))
                    .font(.title2.weight(.medium).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Who, and the weather

/* Under the date: whose timetable this is — a name and a form, which open
   setup again when tapped — and, when the weather is known, the reading. The
   strip is kept tall, so there is open sky beside the two for the sun or moon
   and the clouds to show in, clear of the boxes; tall from the start, as the
   sky is there from the start, so the boxes don't move down when the reading
   comes. */
struct SkyStrip: View {
    let profile: Profile
    let weather: Weather?
    let isDay: Bool
    let edit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            NameButton(profile: profile, edit: edit)
            if let weather {
                WeatherReading(weather: weather, isDay: isDay)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .bottomLeading)
    }
}

/// Whose timetable this is, a name and a form, on glass; tapped, it opens setup again.
struct NameButton: View {
    let profile: Profile
    let edit: () -> Void
    @Environment(\.pageStyle) private var style

    var body: some View {
        if style.isGlass {
            // Wrapped's controls are white pills with the words in the ground's colour
            Button(action: edit) {
                HStack(spacing: 6) {
                    Text(profile.name)
                        .lineLimit(1)
                    Text("·")
                    Text(profile.form)
                        .font(.heavy(.subheadline))
                }
                .font(.subheadline)
                .foregroundStyle(Wrapped.onKey)
                .padding(.horizontal, 14)
                .frame(minHeight: 36)
                .background(.white, in: .capsule)
                .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(profile.name), \(profile.form)")
            .accessibilityHint("Changes your name, form and classes")
        } else {
            pixelBody
        }
    }

    private var pixelBody: some View {
        Button(action: edit) {
            HStack(spacing: 8) {
                Image(systemName: "person.crop.circle")
                Text(profile.name)
                    .fontWeight(.semibold)
                    .lineLimit(1)
                Text(profile.form)
                    .font(.footnote.weight(.bold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(.tint.opacity(0.35), in: .capsule)
            }
            .font(.subheadline)
            .padding(.horizontal, 14)
            .frame(minHeight: 38)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityLabel("\(profile.name), \(profile.form)")
        .accessibilityHint("Changes your name, form and classes")
    }
}

/// The temperature and the conditions, then the place and the day's high and low.
struct WeatherReading: View {
    let weather: Weather
    let isDay: Bool
    @Environment(\.pageStyle) private var style

    var body: some View {
        let range = [weather.high.map { "H " + Weather.degrees($0) }, weather.low.map { "L " + Weather.degrees($0) }]
            .compactMap { $0 }.joined(separator: "  ")
        let detail = [weather.place, range].filter { !$0.isEmpty }
        if style.isGlass {
            // one line on a pill of frosted glass, in the white of the chrome: the sky, the
            // temperature and the conditions, and nothing more
            HStack(spacing: 6) {
                Image(systemName: weather.sky.symbol(isDay: isDay))
                    .symbolRenderingMode(.hierarchical)
                Text(Weather.degrees(weather.temperature))
                    .font(.heavy(.subheadline))
                Text(weather.sky.label(isDay: isDay))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(minHeight: 36)
            .glassPill()
            .accessibilityElement(children: .combine)
        } else {
            pixelBody(detail: detail)
        }
    }

    private func pixelBody(detail: [String]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(Weather.degrees(weather.temperature))
                    .font(.title2.weight(.bold))
                Label(weather.sky.label(isDay: isDay), systemImage: weather.sky.symbol(isDay: isDay))
                    .font(.subheadline.weight(.semibold))
            }
            if !detail.isEmpty {
                Text(detail.joined(separator: " · "))
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Holidays

/* The next national holiday and how long until it: whole days while it is
   more than a day off, then hours, minutes and seconds. The few after it are
   listed underneath. */
struct HolidayCard: View {
    let now: Date
    /// The column the later holidays' symbols sit in; it grows with the text size.
    @ScaledMetric(relativeTo: .subheadline) private var iconWidth: CGFloat = 22
    @Environment(\.pageStyle) private var style

    var body: some View {
        if style.isGlass {
            glassBody
        } else {
            pixelBody
        }
    }

    /* Under Glassmorphism, as a Wrapped stat page: the count large and
       heavy, and the sentence it belongs to beside it, "days until
       Christmas", the name in the heavy face and the rest in the light one.
       The later ones are a list under it, ruled off in the key. */
    @ViewBuilder
    private var glassBody: some View {
        let upcoming = Holidays.upcoming(at: now)
        if let next = upcoming.first {
            let countdown = Holidays.countdown(to: next, at: now)
            VStack(alignment: .leading, spacing: 12) {
                Text(countdown == .today ? "Holiday today" : "Next holiday")
                    .boxTitle(.red)
                HStack(alignment: .center, spacing: 14) {
                    // the figure takes its width first, and the sentence wraps in what is left
                    CountdownBadge(countdown: countdown, now: now)
                        .layoutPriority(1)
                    VStack(alignment: .leading, spacing: 3) {
                        RisingText(text: Text.words([(countdownWords(countdown), .light(.title3)), (next.name, .heavy(.title3))]),
                                   topic: countdownWords(countdown) + next.name)
                            .lineLimit(3)
                            .minimumScaleFactor(0.7)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("\(next.localName) · \(next.dateText)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        if let off = next.dayOffText {
                            Text(off)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                let later = upcoming.dropFirst().prefix(3)
                if !later.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(later) { holiday in
                            HStack(spacing: 10) {
                                Text(holiday.name)
                                    .font(.heavy(.subheadline))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Text(Holidays.short(holiday.start))
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                CountdownLabel(countdown: Holidays.countdown(to: holiday, at: now), now: now)
                                    .font(.footnote.monospacedDigit())
                            }
                            .padding(.vertical, 9)
                            .overlay(alignment: .top) { KeyRule() }
                        }
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .box()
        }
    }

    /// What goes before the holiday's name, by how far off it is.
    private func countdownWords(_ countdown: Countdown) -> String {
        switch countdown {
        case .today: "Today is "
        case .timer: "to go until "
        case .days(let days): days == 1 ? "day until " : "days until "
        }
    }

    @ViewBuilder
    private var pixelBody: some View {
        let upcoming = Holidays.upcoming(at: now)
        if let next = upcoming.first {
            let countdown = Holidays.countdown(to: next, at: now)
            VStack(alignment: .leading, spacing: 12) {
                Label(countdown == .today ? "Holiday today" : "Next holiday", systemImage: next.symbol)
                    .font(.boxTitle)
                    .textCase(.uppercase)
                    .foregroundStyle(.red)
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(next.name)
                            .font(.title2.weight(.bold))
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                        Text("\(next.localName) · \(next.dateText)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        if let off = next.dayOffText {
                            Text(off)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                    CountdownBadge(countdown: countdown, now: now)
                }
                let later = upcoming.dropFirst().prefix(3)
                if !later.isEmpty {
                    Divider()
                    ForEach(later) { holiday in
                        let name = Text(holiday.name).font(.subheadline.weight(.semibold))
                        let date = Text(Holidays.short(holiday.start)).font(.footnote).foregroundStyle(.secondary)
                        HStack(spacing: 10) {
                            Image(systemName: holiday.symbol)
                                .foregroundStyle(.red)
                                .frame(width: iconWidth)
                            // on one line while there is room; with larger text the date drops under the name
                            ViewThatFits(in: .horizontal) {
                                HStack(spacing: 4) {
                                    name.lineLimit(1)
                                    Spacer(minLength: 4)
                                    date.lineLimit(1)
                                }
                                VStack(alignment: .leading, spacing: 0) {
                                    name
                                    date
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            CountdownLabel(countdown: Holidays.countdown(to: holiday, at: now), now: now)
                                .font(.footnote.weight(.semibold).monospacedDigit())
                                .frame(minWidth: 62, alignment: .trailing)
                        }
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular.tint(Color.red.opacity(0.08)), in: .rect(cornerRadius: 28))
        }
    }
}

/// The count, large: "6 days", or the clock running down once it is under one.
struct CountdownBadge: View {
    let countdown: Countdown
    let now: Date
    @Environment(\.pageStyle) private var style

    var body: some View {
        if style.isGlass {
            // Wrapped's stat figure: heavy and a little narrower than its letters, in red;
            // the words that go with it are in the sentence beside it
            Group {
                switch countdown {
                case .today:
                    Text("Today")
                        .font(.system(size: 30, weight: .black).width(.expanded))
                case .timer(let start):
                    Text(timerInterval: now...start, countsDown: true)
                        .font(.system(size: 34, weight: .black).monospacedDigit())
                case .days(let days):
                    // counted up from nought as the page opens
                    CountUp(value: days)
                        .font(.system(size: 64, weight: .black))
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            // the one red on the page: the count to the next day off
            .foregroundStyle(.red)
        } else {
            pixelBody
        }
    }

    private var pixelBody: some View {
        VStack(alignment: .trailing, spacing: -2) {
            switch countdown {
            case .today:
                Text("Today")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
            case .timer(let start):
                Text(timerInterval: now...start, countsDown: true)
                    .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                    .multilineTextAlignment(.trailing)
                Text("to go")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case .days(let days):
                Text("\(days)")
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                Text("days")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .foregroundStyle(.red)
    }
}


// MARK: - Now

struct NowCard: View {
    let snapshot: Snapshot
    let now: Date
    @Environment(\.pageStyle) private var style

    var body: some View {
        if style.isGlass {
            glassBody
        } else {
            pixelBody
        }
    }

    /* Under Glassmorphism, as a Wrapped page says a thing: one sentence with
       its data in the heavy face and the words round it in the light one —
       "Physics HL ends in 23 min" — then the room and the teacher, and the
       time running out as Wrapped's white timer line. */
    private var glassBody: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let current = snapshot.current {
                Text("Now · until \(Timetable.hhmm(current.segment.end))")
                    .boxTitle(.accentColor)
                sentence(current.segment.shortTitle, " ends in ", "\(minutesLeft(current)) min")
                Details(segment: current.segment, showsStaff: isFirstClass(current))
                TimerLine(progress: current.progress(at: now))
                    .padding(.top, 2)
                if let next = snapshot.upcoming.first {
                    NextLine(item: next, label: "Next")
                        .padding(.top, 4)
                }
            } else if let holiday = snapshot.holidayToday {
                Text("No class today")
                    .boxTitle(.red)
                Text(holiday.name)
                    .font(.heavy(.title))
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                Text("\(holiday.localName) · \(holiday.offReason)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let next = snapshot.upcoming.first {
                    NextLine(item: next, label: snapshot.dayLabel)
                        .padding(.top, 4)
                }
                daysOffAhead
            } else if let next = snapshot.upcoming.first {
                Text("Next · \(snapshot.dayLabel)")
                    .boxTitle(.accentColor)
                if snapshot.isToday {
                    sentence(next.segment.shortTitle, " in ", "\(minutesLeft(until: next.start)) min")
                } else {
                    sentence(next.segment.shortTitle, " at ", Timetable.hhmm(next.segment.start))
                }
                Details(segment: next.segment, showsStaff: isFirstClass(next))
                daysOffAhead
            } else {
                Text("Nothing on the timetable")
                    .font(.heavy(.headline))
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .box()
    }

    /// "Physics HL ends in 23 min": the name and the figure heavy, the words between light.
    /// A new class brings it up a word at a time; the minutes tick over in place.
    private func sentence(_ name: String, _ words: String, _ figure: String) -> some View {
        RisingText(text: Text.words([(name, .heavy(.title2)), (words, .light(.title2)), (figure, .heavy(.title2))]),
                   topic: name + words)
            .lineLimit(3)
            .minimumScaleFactor(0.6)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Whether this is the day's first class, its form time: the one whose teacher is named.
    private func isFirstClass(_ item: TimedSegment) -> Bool {
        snapshot.day.first(where: \.segment.isLesson)?.id == item.id
    }

    @ViewBuilder
    private var pixelBody: some View {
        let tint = snapshot.holidayToday != nil ? .red : snapshot.focus?.segment.tint ?? .accentColor
        VStack(alignment: .leading, spacing: 10) {
            if let current = snapshot.current {
                Label("Now", systemImage: current.segment.symbol)
                    .font(.boxTitle)
                    .textCase(.uppercase)
                    .foregroundStyle(current.segment.tint)
                Text(current.segment.shortTitle)
                    .font(.largeTitle.weight(.bold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                Details(segment: current.segment)
                ProgressView(value: current.progress(at: now))
                    .tint(current.segment.tint)
                HStack {
                    Text("\(minutesLeft(current)) min left")
                    Spacer()
                    Text("until \(Timetable.hhmm(current.segment.end))")
                }
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
                if let next = snapshot.upcoming.first {
                    Divider()
                    NextLine(item: next, label: "Next")
                }
            } else if let holiday = snapshot.holidayToday {
                // a weekday with no school on it says so, and why, before it says what is next
                Label("No class today", systemImage: holiday.symbol)
                    .font(.boxTitle)
                    .textCase(.uppercase)
                    .foregroundStyle(.red)
                Text(holiday.name)
                    .font(.largeTitle.weight(.bold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                Text("\(holiday.localName) · \(holiday.offReason)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let next = snapshot.upcoming.first {
                    Divider()
                    NextLine(item: next, label: snapshot.dayLabel)
                }
                daysOffAhead
            } else if let next = snapshot.upcoming.first {
                Label("Next · \(snapshot.dayLabel)", systemImage: "arrow.forward.circle")
                    .font(.boxTitle)
                    .textCase(.uppercase)
                    .foregroundStyle(next.segment.tint)
                Text(next.segment.shortTitle)
                    .font(.largeTitle.weight(.bold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                Text("\(Timetable.hhmm(next.segment.start))–\(Timetable.hhmm(next.segment.end))")
                    .font(.headline.monospacedDigit())
                Details(segment: next.segment)
                if snapshot.isToday {
                    Text("in \(minutesLeft(until: next.start)) min")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                daysOffAhead
            } else {
                Label("Nothing on the timetable", systemImage: "calendar")
                    .font(.headline)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular.tint(tint.opacity(0.15)), in: .rect(cornerRadius: 28))
    }

    /// Why the next class is not on the next day: the holiday in between.
    @ViewBuilder
    private var daysOffAhead: some View {
        if let note = snapshot.daysOffAhead {
            Label(note, systemImage: "flag.fill")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(style.tint(.red))
        }
    }

    private func minutesLeft(_ item: TimedSegment) -> Int { minutesLeft(until: item.end) }

    private func minutesLeft(until date: Date) -> Int {
        max(0, Int((date.timeIntervalSince(now) / 60).rounded(.up)))
    }
}

/// Room and teacher, under a name.
struct Details: View {
    let segment: Segment
    /// Under Glassmorphism, only the day's first class names its teacher.
    var showsStaff = true

    var body: some View {
        let parts = [segment.place, showsStaff ? segment.staff : ""].filter { !$0.isEmpty }
        if !parts.isEmpty {
            Text(parts.joined(separator: " · "))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

struct NextLine: View {
    let item: TimedSegment
    let label: String
    @Environment(\.pageStyle) private var style

    var body: some View {
        if style.isGlass {
            // ruled off from the class above it, and said in the key: "Next  Maths  10:10 · S204"
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(label)
                    .font(.light(.footnote))
                    .tracking(0.6)
                    .foregroundStyle(.secondary)
                Text(item.segment.title)
                    .font(.heavy(.subheadline))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 6)
                Text([Timetable.hhmm(item.segment.start), item.segment.place].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.footnote.monospacedDigit())
                    .lineLimit(1)
            }
            .padding(.top, 10)
            .overlay(alignment: .top) { KeyRule() }
        } else {
            pixelBody
        }
    }

    private var pixelBody: some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Capsule()
                .fill(item.segment.tint)
                .frame(width: 4, height: 30)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.segment.title)
                    .font(.subheadline.weight(.semibold))
                Text([Timetable.hhmm(item.segment.start), item.segment.place].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - The ten days

/* Each week gets a row of its own, marked Odd and Even in the gutter (they
   were ١ and ٢, as the dock marks them, and said less). The published
   timetable numbers Week 1's columns and names Week 2's, so the rows carry
   1-5 and Mon-Fri. */
struct DayPicker: View {
    @Binding var picked: Int?
    let shown: Int
    let today: Int?
    /// The day the page shows when it is left to follow the clock.
    let followed: Int?
    /// The days off for a national holiday, by cycle day, in this fortnight.
    let daysOff: [DayOff?]
    @Environment(\.pageStyle) private var style

    var body: some View {
        VStack(spacing: 6) {
            ForEach(0..<2, id: \.self) { week in
                HStack(spacing: 6) {
                    Text(Timetable.weekMarks[week])
                        .font(style.isGlass ? .light(.caption2)
                              : DayPicker.big ? .system(size: 12, weight: .semibold) : .caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        // one line, smaller if a large text size won't fit it:
                        // the gutter is the same width on both rows, so the days line up
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(width: DayPicker.big ? 36 : 34)
                        .accessibilityHidden(true)
                    ForEach(0..<5, id: \.self) { weekday in
                        dayButton(week * 5 + weekday)
                    }
                }
            }
        }
        .padding(Self.inset)
        .box(cornerRadius: 24)
    }

    /// The box's padding round the chips.
    static let inset: CGFloat = 10

    /// Larger on a Mac, where the picker is a window's half and not a
    /// phone's width, and the days read small across it.
    #if os(macOS)
    static let big = true
    #else
    static let big = false
    #endif

    private func dayButton(_ day: Int) -> some View {
        let week = day / 5, weekday = day % 5
        let isShown = day == shown
        let holiday = daysOff[day]?.holiday
        return Button {
            // picking the day the clock is on anyway is going back to the clock,
            // not a pick: left as one, "Today" stayed up over today's own list
            withAnimation(.snappy) { picked = day == followed ? nil : day }
        } label: {
            if style.isGlass {
                // Wrapped's chips: the one picked filled in the key with the words in the
                // ground's colour, the rest white on the dark; a day off is in the key. The
                // label alone, small and in the middle, and the chip's corner concentric
                // with the box's, the box's padding less round
                let chip = RoundedRectangle(cornerRadius: style.innerRadius(0, gap: Self.inset), style: .continuous)
                Text(week == 0 ? "\(weekday + 1)" : Timetable.dayNames[weekday])
                    .font((Self.big ? Font.system(size: 13) : .caption).weight(.black).width(.expanded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, minHeight: Self.big ? 46 : 44)
                    .foregroundStyle(isShown ? Wrapped.onKey : holiday != nil ? style.keyColor : .white)
                    .background(isShown ? style.keyColor : Wrapped.scrim, in: chip)
                    .contentShape(chip)
            } else {
                VStack(spacing: 3) {
                    Text(week == 0 ? "\(weekday + 1)" : Timetable.dayNames[weekday])
                        .font((Self.big ? Font.system(size: 14.5) : .subheadline).weight(isShown ? .bold : .regular))
                    Circle()
                        .fill(day == today ? Color.yellow : .clear)
                        .frame(width: Self.big ? 6 : 5, height: Self.big ? 6 : 5)
                }
                .frame(maxWidth: .infinity, minHeight: Self.big ? 46 : 44)
                // a day off is in red, as a calendar prints one
                .foregroundStyle(holiday != nil ? Color.red : isShown ? Color.primary : .secondary)
                .background {
                    if isShown { Capsule().fill(.tint.opacity(0.2)) }
                }
                .contentShape(.capsule)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(Timetable.dayNames[weekday]), \(Timetable.weekName(week))" + (holiday.map { ", no class, \($0.name)" } ?? "")
                            // under Glassmorphism no dot marks today, so it is said
                            + (style.isGlass && day == today ? ", today" : ""))
        .accessibilityAddTraits(isShown ? .isSelected : [])
    }
}

extension Snapshot {
    /* The day the page is on when left to follow the clock: the one the
       snapshot has turned to, except on a weekday off for a holiday, which is
       today all day — it has no last bell to turn over at, and its own list
       is what says there is no class. */
    var followedDay: Int? {
        let today = Timetable.cycleDay(of: date)
        return holidayToday != nil ? today : day.first?.cycleDay ?? today
    }

    /* Which of the ten days are off for a national holiday, by cycle day.
       The picker's days are days of the cycle and carry no dates, so each is
       taken for the date it falls on this week or next; the day the page
       follows the clock to is the one date known for certain. */
    var cycleDaysOff: [DayOff?] {
        var dates = Timetable.fortnight(at: date)
        if let first = day.first { dates[first.cycleDay] = dayDate }
        return dates.map { date in Holidays.off(on: date).map { DayOff(date: date, holiday: $0) } }
    }
}

// MARK: - The day

/// The day picked, or the one the clock is on: its name, and its classes.
struct DayCard: View {
    let day: Int
    let today: Int?
    let snapshot: Snapshot
    let now: Date
    let dayOff: DayOff?
    @Binding var picked: Int?
    /// How far the card has gone up under the Mac's header: its title stays
    /// at the top of what is left, and the lessons go on up under the title.
    @Environment(\.tucked) private var tucked
    @State private var height: CGFloat = 0
    /// The rows' time column, and how wide a time is drawn in it: the title
    /// starts where the times do, under it.
    var metrics = RowMetrics()
    @State private var timeWidth: CGFloat = 0
    @Environment(\.pageStyle) private var style

    private static let weekdays = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday"]

    var body: some View {
        // the title rides down the card as it goes under, until there is only room for the title
        let pinned = max(0, min(tucked, height - 72))
        VStack(alignment: .leading, spacing: 6) {
            header
                .offset(y: pinned)
                .zIndex(1)
            DayList(day: day, live: day == today, now: now, dayOff: dayOff)
                .mask(alignment: .top) { Rectangle().padding(.top, pinned) }
        }
        .padding(.horizontal, Self.inset)
        // under Glassmorphism the banner sits as far in from the top as from the sides
        .padding(.top, style.isGlass ? Self.inset : 14)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .box()
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
    }

    /// Which day the list underneath is: "Tomorrow · Monday · Even week", with
    /// the way back to the clock once a day has been picked by hand.
    @ViewBuilder
    private var header: some View {
        if style.isGlass {
            banner
        } else {
            pixelHeader
        }
    }

    private var lead: String? {
        day == today ? "Today"
            : !snapshot.isToday && snapshot.day.first?.cycleDay == day ? snapshot.dayLabel
            : nil
    }

    private var pixelHeader: some View {
        let lead = lead
        let name = Self.weekdays[day % 5]
        // the button is set on the middle of the title's line, not on its
        // baseline: its own text is smaller, and by the baseline it hung low
        return HStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(lead == name ? name : lead ?? name)
                    .display(.dayTitle)
                Text((lead == nil || lead == name ? "" : name + " · ") + Timetable.weekName(day / 5))
                    .font(.dayTitleDetail)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if picked != nil {
                Button {
                    withAnimation(.snappy) { picked = nil }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.uturn.backward")
                        Text("Today")
                    }
                }
                .buttonStyle(PillButtonStyle(compact: true))
            }
        }
        // a row of some height, so the title has room over and under it; and
        // the same with the button in it or not, so the list does not shift
        .frame(minHeight: 44)
        // in line with the times down the rows, which sit at the right of their column: at the
        // column's own left edge, the title stood out to the left of everything under it
        .padding(.leading, 12 + max(0, metrics.time - timeWidth))
        .padding(.trailing, 12)
        .background(alignment: .leading) {
            Text("00:00")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .fixedSize()
                .hidden()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { timeWidth = $0 }
        }
    }

    /* Under Glassmorphism, the day on a banner across the top of the card:
       filled in the key, its words in the ground's colour and centred, and
       its corners concentric with the card's. Once a day has been picked by
       hand, the way back to the clock is a white button at its right. */
    private var banner: some View {
        let lead = lead
        let name = Self.weekdays[day % 5]
        return VStack(spacing: 2) {
            Text(lead == name ? name : lead ?? name)
                .display(.dayTitle)
            Text((lead == nil || lead == name ? "" : name + " · ") + Timetable.weekName(day / 5))
                .font(.light(.subheadline))
                .opacity(0.72)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .foregroundStyle(Wrapped.onKey)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        // the same room either side, so the words stay centred with the button there or not
        .padding(.horizontal, 52)
        .background(style.keyColor, in: RoundedRectangle(cornerRadius: style.innerRadius(0, gap: Self.inset), style: .continuous))
        .overlay(alignment: .trailing) {
            if picked != nil {
                Button {
                    withAnimation(.snappy) { picked = nil }
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Wrapped.onKey)
                        .frame(width: 34, height: 34)
                        .background(.white, in: .circle)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .padding(.trailing, 10)
                .accessibilityLabel("Back to today")
            }
        }
    }

    /// Under Glassmorphism, how far in from the card's edge its banner sits.
    private static let inset: CGFloat = 8
}

extension EnvironmentValues {
    /// How far a box has gone up under the header that the Mac's page tucks
    /// its boxes under: nought on the phone, whose page scrolls plainly.
    @Entry var tucked: CGFloat = 0
}

/* The boxes' titles, larger on a Mac: there a box is half a window wide,
   and the phone's captions read small across it, in either backdrop. */
extension Font {
    /// A box's title in capitals: "NOW", "NEXT HOLIDAY", "HOMEWORK".
    static var boxTitle: Font {
        #if os(macOS)
        .system(size: 14, weight: .bold)
        #else
        .caption.weight(.bold)
        #endif
    }

    /// The day card's title, "Today", and what follows it, "Friday · Even week".
    static var dayTitle: Font {
        #if os(macOS)
        .system(size: 21, weight: .bold)
        #else
        .title3.weight(.bold)
        #endif
    }

    static var dayTitleDetail: Font {
        #if os(macOS)
        .system(size: 14)
        #else
        .subheadline
        #endif
    }
}

extension Color {
    /// The plain background of a page, light or dark: the colour the words
    /// on a pill are cut out in.
    static var plainBackground: Color {
        #if os(macOS)
        Color(nsColor: .windowBackgroundColor)
        #else
        Color(uiColor: .systemBackground)
        #endif
    }
}

/* The buttons on a day's card, Today and Show: a pill filled in the text's
   own colour, with the words cut out of it in the background's, lifted a
   little off the card and giving under the finger. As tinted text, and then
   as a pale pill of the tint, Today was first lost against a blue sky and
   then read as a label; filled, it stands off any sky and looks like what it
   is. The fill is not quite solid, so some of the sky comes through it. */
struct PillButtonStyle: ButtonStyle {
    /// The small one, for the end of a title's line: no taller than the title.
    var compact = false
    /// Under Glassmorphism, Wrapped's pill: white, with the words in the ground's colour.
    @Environment(\.pageStyle) private var style

    func makeBody(configuration: Configuration) -> some View {
        // what it takes a touch on reaches this far past what is drawn
        let reach: CGFloat = compact ? 9 : 5
        configuration.label
            .font((compact ? Font.footnote : .subheadline).weight(.semibold))
            .foregroundStyle(style.isGlass ? Wrapped.onKey : Color.plainBackground)
            .padding(.horizontal, compact ? 10 : 14)
            .frame(minHeight: compact ? 26 : 34)
            .background(style.isGlass ? Color.white.opacity(configuration.isPressed ? 0.7 : 1)
                        : Color.primary.opacity(configuration.isPressed ? 0.5 : 0.7), in: .capsule)
            .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
            .padding(reach)
            .contentShape(.rect)
            .padding(-reach)
    }
}

/* In place of a day's classes when it is off for a national holiday: that
   there are none, which holiday it is, and the date it takes out. Show
   brings the day's usual classes up under it all the same, for looking at
   what the cycle has there, and Hide puts them away again. */
struct DayOffNotice: View {
    let dayOff: DayOff
    @Binding var showsUsual: Bool
    @Environment(\.pageStyle) private var style

    var body: some View {
        let holiday = dayOff.holiday
        VStack(spacing: 4) {
            VStack(spacing: 4) {
                Image(systemName: holiday.symbol)
                    .font(.largeTitle)
                    .foregroundStyle(style.tint(.red))
                    .padding(.bottom, 6)
                    .accessibilityHidden(true)
                Text("No class")
                    .display(.title3.weight(.bold))
                Text("\(holiday.name) · \(holiday.localName)")
                    .font(.subheadline.weight(.semibold))
                Text("\(Holidays.short(dayOff.date)) · \(holiday.offReason)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            Button {
                withAnimation(.snappy) { showsUsual.toggle() }
            } label: {
                Label(showsUsual ? "Hide" : "Show", systemImage: showsUsual ? "eye.slash" : "eye")
            }
            .buttonStyle(PillButtonStyle())
            .padding(.top, 12)
            .accessibilityLabel(showsUsual ? "Hide the usual classes" : "Show the usual classes")
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 28)
        .padding(.bottom, showsUsual ? 12 : 22)
        .padding(.horizontal, 12)
    }
}

/// One day, in order. When it is today, what's done is greyed back and the
/// block running now fills across as it runs down. A day off for a holiday
/// has none of it: the cycle's classes for that day are not on, and are
/// only listed, under the notice, when asked for.
struct DayList: View {
    let day: Int
    let live: Bool
    let now: Date
    var dayOff: DayOff?
    /// Whether a day off has its usual classes listed under its notice.
    @State private var showsUsual = false
    @Environment(\.pageStyle) private var style

    var body: some View {
        Group {
            if let dayOff {
                VStack(spacing: 4) {
                    DayOffNotice(dayOff: dayOff, showsUsual: $showsUsual)
                    if showsUsual {
                        Text("Usual classes — not on")
                            .font(.caption.weight(.bold))
                            .textCase(.uppercase)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                        // none of it is running, whatever the time
                        list(live: false)
                    }
                }
            } else {
                list(live: live)
            }
        }
        // asked for on one day off, not on every one after it
        .onChange(of: day) { showsUsual = false }
    }

    /// The day's classes: under Glassmorphism, down a line (GlassTimeline).
    @ViewBuilder
    private func list(live: Bool) -> some View {
        if style.isGlass {
            GlassTimeline(line: Timetable.lines[day], live: live, now: now)
        } else {
            rows(live: live)
        }
    }

    private func rows(live: Bool) -> some View {
        let cal = Timetable.calendar
        let minute = Double(cal.component(.hour, from: now) * 60 + cal.component(.minute, from: now))
            + Double(cal.component(.second, from: now)) / 60
        let line = Timetable.lines[day]
        return VStack(spacing: 4) {
            if line.isEmpty {
                Text("Nothing on this day.")
                    .foregroundStyle(.secondary)
                    .padding()
            }
            ForEach(Array(line.enumerated()), id: \.offset) { index, segment in
                let isNow = live && Double(segment.start) <= minute && minute < Double(segment.end)
                let isDone = live && minute >= Double(segment.end)
                let progress = isNow ? (minute - Double(segment.start)) / Double(segment.minutes) : 0
                Group {
                    if segment.isLesson {
                        LessonRow(segment: segment, isNow: isNow, minutesLeft: Int((Double(segment.end) - minute).rounded(.up)),
                                  progress: progress)
                    } else {
                        GapRow(segment: segment)
                    }
                }
                .background(alignment: .leading) {
                    if isNow {
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 16).fill(segment.tint.opacity(0.08))
                            GeometryReader { geo in
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(segment.tint.opacity(0.22))
                                    .frame(width: max(16, geo.size.width * progress))
                            }
                        }
                    }
                }
                .opacity(isDone ? 0.45 : 1)
            }
        }
    }
}

/* The width of the time column down the left of a day, and the gap either
   side of the colour bar. Both grow with the text size in Settings, so a time
   is never broken over two lines and the rows stay in line with each other. */
struct RowMetrics: DynamicProperty {
    @ScaledMetric(relativeTo: .subheadline) var time: CGFloat = 54
    @ScaledMetric(relativeTo: .subheadline) var gap: CGFloat = 12
}

/// A class in the day's list. Clicked, it shows the class's homework.
struct LessonRow: View {
    let segment: Segment
    let isNow: Bool
    let minutesLeft: Int
    /// How far through it is, while it is on.
    var progress: Double = 0
    var metrics = RowMetrics()
    @State private var showsHomework = false
    @State private var showsSchool = false

    var body: some View {
        Button {
            showsHomework = true
        } label: {
            pixelRow
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showsHomework) {
            HomeworkList(segment: segment, now: .now)
        }
        .accessibilityHint("Shows its homework")
        .sheet(isPresented: $showsSchool) {
            SchoolView(rooms: segment.schoolRooms, tint: segment.tint)
        }
    }

    private var pixelRow: some View {
        HStack(alignment: .top, spacing: metrics.gap) {
            VStack(alignment: .trailing, spacing: 1) {
                Text(Timetable.hhmm(segment.start))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text("\(segment.minutes) min")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: metrics.time, alignment: .trailing)
            RoundedRectangle(cornerRadius: 2)
                .fill(segment.tint)
                .frame(width: 4)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(segment.lessons, id: \.self) { lesson in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(lesson.name)
                            .font(.body.weight(.semibold))
                        let detail = [lesson.room, lesson.staff.joined(separator: ", ")].filter { !$0.isEmpty }
                        if !detail.isEmpty {
                            Text(detail.joined(separator: " · "))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 6) {
                if isNow {
                    Text("\(minutesLeft) min")
                        .font(.footnote.weight(.semibold).monospacedDigit())
                        .foregroundStyle(segment.tint)
                }
                HomeworkBadge(segment: segment, tint: segment.tint)
                if !segment.schoolRooms.isEmpty {
                    Button {
                        showsSchool = true
                    } label: {
                        Image(systemName: "building.2.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(segment.tint)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(segment.tint.opacity(0.16), in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Where it is in school")
                }
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct GapRow: View {
    let segment: Segment
    var metrics = RowMetrics()

    var body: some View {
        pixelBody
    }

    private var pixelBody: some View {
        HStack(spacing: metrics.gap) {
            Text(Timetable.hhmm(segment.start))
                .font(.footnote.monospacedDigit())
                .lineLimit(1)
                .frame(width: metrics.time, alignment: .trailing)
            Image(systemName: segment.symbol)
                .frame(width: 4)
            Text("\(segment.title) — \(segment.minutes) min")
            Spacer(minLength: 0)
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .padding(.vertical, 6)
        .padding(.horizontal, 12)
    }
}
