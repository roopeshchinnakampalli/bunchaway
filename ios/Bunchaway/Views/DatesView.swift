import SwiftUI

struct DatesView: View {
    @Environment(Store.self) private var store
    let trip: Trip
    let sums: TripSums
    let friends: Friends
    let me: Member
    /// The first day of the month on screen, once the person has picked one
    @State private var picked: String?
    @State private var choosing = false

    private var start: String? { trip.startDate ?? sums.bestDates.first?.start }
    private var today: String { Day.string(.now) }
    private var month: String { picked ?? String((start ?? today).prefix(8)) + "01" }

    var body: some View {
        let iOrganize = me.role == "organizer"
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("When are you free?").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                Text("Tap the days that work for you. Each color is one friend.").foregroundStyle(Color.muted)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), alignment: .leading)], alignment: .leading, spacing: 6) {
                    ForEach(friends.here) { friend in
                        HStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 3).fill(friend.color).frame(width: 12, height: 12)
                            Text(friend.name).font(.subheadline.weight(.medium)).lineLimit(1)
                        }
                    }
                }
                HStack(spacing: 0) {
                    Text(Day.date(month), format: .dateTime.month(.wide).year()).font(.title3.weight(.semibold))
                    Spacer()
                    Button("Earlier month", systemImage: "chevron.left") { move(-1) }.frame(width: 44, height: 44).disabled(month <= today)
                    Button("Later month", systemImage: "chevron.right") { move(1) }.frame(width: 44, height: 44)
                }
                .labelStyle(.iconOnly).padding(.top, 4)
                calendar
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(start.map { Day.range($0, nights: trip.nights) } ?? "No match yet").font(.title3.weight(.semibold))
                        let note = trip.datesNote(sums, friends)
                        Text(iOrganize || trip.startDate != nil ? note : "\(note). \(trip.organizerName(friends)) sets the dates.")
                            .font(.subheadline).foregroundStyle(Color.muted)
                    }
                    Spacer(minLength: 0)
                    if iOrganize { SmallButton(title: trip.startDate == nil ? "Set dates" : "Change") { choosing = true } }
                }
                .padding(.top, 6)
            }
            .foregroundStyle(Color.ink).padding(.horizontal, 20).padding(.bottom, 24)
        }
        .background(.white)
        .sheet(isPresented: $choosing) { ChooseDates(trip: trip, sums: sums) }
    }

    private func move(_ months: Int) {
        picked = Day.string(Day.calendar.date(byAdding: .month, value: months, to: Day.date(month)) ?? .now)
    }

    private enum Cell: Hashable, Identifiable {
        case weekday(Int), blank(Int), day(Int)
        var id: Self { self }
    }

    private var calendar: some View {
        let first = Day.date(month)
        let count = Day.calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        let blanks = (Day.calendar.component(.weekday, from: first) - Day.calendar.firstWeekday + 7) % 7
        let names = Day.calendar.shortStandaloneWeekdaySymbols
        let last = start.map { Day.adding(trip.nights, to: $0) }
        // One list, so every cell has its own identity. A grid drops cells whose ids repeat.
        let cells = (0..<7).map(Cell.weekday) + (0..<blanks).map(Cell.blank) + (0..<count).map(Cell.day)
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 4) {
            ForEach(cells) { cell in
                switch cell {
                case .weekday(let i): Text(names[(Day.calendar.firstWeekday - 1 + i) % 7]).font(.footnote).foregroundStyle(Color.muted)
                case .blank: Color.clear
                case .day(let i): day(Day.adding(i, to: month), column: (blanks + i) % 7, last: last)
                }
            }
        }
    }

    private func day(_ day: String, column: Int, last: String?) -> some View {
        let inTrip = start != nil && last != nil && day >= start! && day <= last!
        let mine = me.isFree(day)
        let past = day < today
        let free = friends.here.filter { trip.member($0.id)?.isFree(day) == true }
        // The trip's days join up into one band
        let left: CGFloat = !inTrip || day == start || column == 0 ? 14 : 0
        let right: CGFloat = !inTrip || day == last || column == 6 ? 14 : 0
        return Button { store.toggleDay(trip, me, day) } label: {
            VStack {
                Text("\(Day.number(day))").font(.system(size: 17, weight: .semibold)).foregroundStyle(inTrip ? .white : Color.ink)
                Spacer(minLength: 0)
                Strap(friends: friends.here, on: { free.contains($0) }, off: inTrip ? Color(0x3D586A) : .notYet, gap: 1).frame(height: 10)
            }
            .padding(.horizontal, 6).padding(.top, 6).padding(.bottom, 8)
            .frame(height: 56).opacity(past ? 0.4 : 1)
            .background(inTrip ? Color.ink : mine ? Color(0xFFF0C2) : .clear,
                        in: .rect(topLeadingRadius: left, bottomLeadingRadius: left, bottomTrailingRadius: right, topTrailingRadius: right))
            .contentShape(.rect)
        }
        .buttonStyle(.plain).disabled(past)
        .accessibilityLabel("\(Day.date(day).formatted(.dateTime.month(.wide).day())), \(free.count) of \(friends.here.count) free\(mine ? ", including you" : "")")
        .accessibilityAddTraits(mine ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: mine)
    }
}

private struct ChooseDates: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let trip: Trip
    let sums: TripSums
    @State private var other = Date.now

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(sums.bestDates, id: \.start) { option in
                        Button { set(option.start) } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(Day.range(option.start, nights: trip.nights)).font(.headline).foregroundStyle(Color.ink)
                                    Text("\(option.freeMembers.count) of \(trip.people.count) free the whole time").font(.subheadline).foregroundStyle(Color.muted)
                                }
                                Spacer()
                                if option.start == trip.startDate { Image(systemName: "checkmark").accessibilityLabel("Set now") }
                            }
                        }
                    }
                    if sums.bestDates.isEmpty { Text("Nobody has marked \(trip.nights + 1) days in a row yet. You can still pick any day.").foregroundStyle(Color.muted) }
                } header: { if !sums.bestDates.isEmpty { Text("These suit the most people") } }
                Section("Or pick another first day") {
                    DatePicker("First day", selection: $other, in: Calendar.current.startOfDay(for: .now)..., displayedComponents: .date)
                    Button("Set \(Day.range(Day.string(other), nights: trip.nights))") { set(Day.string(other)) }
                }
                if trip.startDate != nil { Section { Button("Clear the dates", role: .destructive) { set(nil) } } }
            }
            .navigationTitle("Set the dates").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .onAppear { if let start = trip.startDate ?? sums.bestDates.first?.start { other = max(Day.date(start), .now) } }
    }

    private func set(_ day: String?) {
        store.setStart(trip, day)
        dismiss()
    }
}
