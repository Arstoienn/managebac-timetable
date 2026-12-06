import SwiftUI

/// Settings' section for the iPad's idle screen.
struct IdleSettings: View {
    @AppStorage(IdleMode.onChargeKey) private var onCharge = true
    @AppStorage(IdleMode.bedtimeKey) private var bedtime = IdleMode.standardBedtime
    @AppStorage(IdleMode.wakeKey) private var wake = IdleMode.standardWake
    @AppStorage(Agenda.listKey) private var list = ""

    var body: some View {
        let agenda = Agenda.shared
        Toggle(isOn: $onCharge) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Show when charging")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                Text("While Timetable is open and the iPad is plugged in.")
            }
        }
        .onChange(of: onCharge) { IdleMode.shared.update() }
        Button("Open the idle screen now") { IdleMode.shared.open() }
            .font(.body.weight(.semibold))
            .foregroundStyle(.tint)
        Divider()
        DatePicker("Night from", selection: time($bedtime), displayedComponents: .hourAndMinute)
            .font(.body)
            .foregroundStyle(.primary)
        DatePicker("Until", selection: time($wake), displayedComponents: .hourAndMinute)
            .font(.body)
            .foregroundStyle(.primary)
        Text("At night the room turns dim red, everyone goes to bed, and the screen is turned right down.")
        Divider()
        if agenda.access == .allowed {
            Picker("Reminders", selection: $list) {
                Text("All lists").tag("")
                ForEach(agenda.lists, id: \.id) { Text($0.title).tag($0.id) }
            }
            .font(.body)
            .foregroundStyle(.primary)
            .onChange(of: list) { Task { await agenda.fetch() } }
            .task { await agenda.fetch() }
        } else {
            Button("Show Reminders on the idle screen") { Task { await agenda.ask() } }
                .font(.body.weight(.semibold))
                .foregroundStyle(.tint)
                .onAppear { agenda.start() }
        }
        Divider()
        Text("To have it come up when you plug the iPad in: in Shortcuts, Automation › New › Charger › Is Connected › Run Immediately, then add Timetable's Open Idle Screen.")
    }

    /// Minutes after midnight, as a time today for the picker.
    private func time(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding {
            Calendar.current.startOfDay(for: .now).addingTimeInterval(TimeInterval(minutes.wrappedValue * 60))
        } set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            minutes.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        }
    }
}
