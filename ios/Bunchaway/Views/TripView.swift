import SwiftUI

enum Part: String, Hashable { case trip, dates, places, costs }

struct TripView: View {
    @Environment(Store.self) private var store
    let trip: Trip
    @Binding var path: [Route]
    @State private var part = Part.trip
    @State private var editing = false
    @State private var adding = false
    @State private var leaving = false
    @State private var deleting = false

    var body: some View {
        let friends = Friends(trip, me: store.userId)
        let sums = store.sums[trip.id] ?? TripSums()
        if let me = trip.me(store.userId) {
            TabView(selection: $part) {
                Tab("Trip", systemImage: "suitcase.fill", value: Part.trip) {
                    Overview(trip: trip, sums: sums, friends: friends, me: me, part: $part) { path.append(.people(trip.id)) }
                }
                Tab("Dates", systemImage: "calendar", value: Part.dates) { DatesView(trip: trip, sums: sums, friends: friends, me: me) }
                Tab("Place", systemImage: "mappin.and.ellipse", value: Part.places) { PlacesView(trip: trip, friends: friends, me: me) }
                Tab("Costs", systemImage: "receipt.fill", value: Part.costs) {
                    CostsView(trip: trip, sums: sums, friends: friends, me: me, add: { adding = true }, settle: { path.append(.settle(trip.id)) })
                }
            }
            .toolbar {
                if part == .trip {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button("Invite friends", systemImage: "person.badge.plus") { path.append(.people(trip.id)) }
                        Menu("More", systemImage: "ellipsis") {
                            if me.role == "organizer" { Button("Edit trip", systemImage: "pencil") { editing = true } }
                            Button("Leave trip", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) { leaving = true }
                            if me.role == "organizer" { Button("Delete trip", systemImage: "trash", role: .destructive) { deleting = true } }
                        }
                    }
                }
                if part == .costs {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Add a cost", systemImage: "plus") { adding = true }.buttonStyle(.glassProminent)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $editing) { TripForm(trip: trip) }
            .sheet(isPresented: $adding) { AddCostView(trip: trip, friends: friends, me: me) }
            .alert("Leave \(trip.name)?", isPresented: $leaving) {
                Button("Leave", role: .destructive) { store.leave(trip) { path = [] } }
                Button("Cancel", role: .cancel) {}
            } message: { Text(leaveNote(me)) }
            .alert("Delete \(trip.name)?", isPresented: $deleting) {
                Button("Delete", role: .destructive) { store.deleteTrip(trip) { path = [] } }
                Button("Cancel", role: .cancel) {}
            } message: { Text("The trip and its costs are deleted for everyone. This can't be undone.") }
            #if DEBUG
            .onAppear {
                let screen = UserDefaults.standard.string(forKey: "screen") ?? ""
                if let wanted = Part(rawValue: screen) { part = wanted }
                if screen == "cost" { part = .costs; adding = true }
            }
            #endif
        }
    }

    private func leaveNote(_ me: Member) -> String {
        guard let next = trip.people.first(where: { $0.id != me.id }) else { return "You're the only one here, so the trip is deleted." }
        return me.role == "organizer"
            ? "\(next.name) becomes the organizer. Your votes and free days are deleted, and costs you're part of stay."
            : "Your votes and free days are deleted. Costs you're part of stay, so everyone's sums still add up."
    }
}

// MARK: Wording

extension Trip {
    func organizerName(_ friends: Friends) -> String { organizer.map { friends[$0.id].name } ?? "The organizer" }

    func datesNote(_ sums: TripSums, _ friends: Friends) -> String {
        if startDate != nil { return "\(organizerName(friends)) set the dates" }
        guard let best = sums.bestDates.first else { return "Tap \(nights + 1) days in a row that work for you" }
        if best.freeMembers.count == people.count { return people.count == 1 ? "You're free the whole time" : "Everyone is free" }
        return "\(best.freeMembers.count) of \(people.count) free the whole time"
    }

    func balanceWords(_ cents: Int) -> String {
        cents > 0 ? "You're owed" : cents < 0 ? "You owe" : costs.isEmpty ? "No costs yet" : "You're all square"
    }
}

// MARK: Overview

private struct Overview: View {
    @Environment(Store.self) private var store
    let trip: Trip
    let sums: TripSums
    let friends: Friends
    let me: Member
    @Binding var part: Part
    let openPeople: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ZStack(alignment: .bottomLeading) {
                    Picture(name: Cover.of(trip.cover).image)
                    Scrim(from: 0.3)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(trip.name).font(.system(size: 44, weight: .bold)).tracking(-1.2).accessibilityAddTraits(.isHeader)
                        Text(trip.subtitle)
                        Button(action: openPeople) { Avatars(friends: friends.here, size: 42).frame(minHeight: 44) }
                            .buttonStyle(.plain).accessibilityLabel("See the people on this trip").padding(.top, 8)
                    }
                    .foregroundStyle(.white).padding(.horizontal, 20).padding(.bottom, 44)
                }
                .frame(height: 420)
                VStack(spacing: 12) {
                    dates
                    HStack(spacing: 12) { place; costs }
                }
                .padding(.horizontal, 16).padding(.top, -26).padding(.bottom, 24)
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(Color.mist)
    }

    private var dates: some View {
        let start = trip.startDate ?? sums.bestDates.first?.start
        return Button { part = .dates } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(start.map { Day.range($0, nights: trip.nights) } ?? "No dates yet").font(.title2.weight(.semibold))
                Text(trip.datesNote(sums, friends)).font(.subheadline).foregroundStyle(Color.muted)
                if let start {
                    HStack(spacing: 8) {
                        ForEach(0...min(trip.nights, 3), id: \.self) { offset in
                            let day = Day.adding(offset, to: start)
                            VStack(spacing: 2) {
                                Text(Day.date(day), format: .dateTime.weekday(.abbreviated)).font(.footnote).foregroundStyle(Color.muted)
                                Text("\(Day.number(day))").font(.title2.weight(.semibold))
                                Strap(friends: friends.here, on: { trip.member($0.id)?.isFree(day) == true }).frame(height: 8).padding(.top, 4)
                            }
                            .padding(.horizontal, 9).padding(.vertical, 10).frame(maxWidth: .infinity)
                            .background(Color.fill, in: .rect(cornerRadius: 16))
                        }
                    }
                    .padding(.top, 12)
                }
            }
            .foregroundStyle(Color.ink).padding(20).frame(maxWidth: .infinity, alignment: .leading).card()
        }
        .buttonStyle(.plain)
    }

    private var place: some View {
        let ranked = store.visiblePlaces(trip).sorted { $0.votes.count > $1.votes.count }
        let top = trip.place ?? ranked.first
        let tied = trip.place == nil && ranked.count > 1 && ranked[0].votes.count == ranked[1].votes.count
        return Button { part = .places } label: {
            ZStack(alignment: .bottomLeading) {
                Picture(name: Cover.of(trip.cover).image)
                Scrim(from: 0.2, strength: 0.8)
                VStack(alignment: .leading, spacing: 0) {
                    if let top, !tied { Avatars(friends: top.votes.map { friends[$0.memberId] }, size: 28, most: 4) }
                    Spacer(minLength: 0)
                    Text(top == nil ? "Add a place" : tied ? "Tied vote" : top?.name ?? "").font(.title3.weight(.semibold)).lineLimit(2)
                    Text(trip.place != nil ? "You're going" : top == nil ? "Nothing suggested yet" : tied ? "Break the tie" : "Ahead with \(plural(top?.votes.count ?? 0, "vote"))").font(.footnote)
                }
                .foregroundStyle(.white).multilineTextAlignment(.leading).padding(16)
            }
            .frame(height: 186).clipShape(.rect(cornerRadius: 28)).contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private var costs: some View {
        let mine = sums.balances.first { $0.memberId == me.id }?.cents ?? 0
        return Button { part = .costs } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text(trip.costs.isEmpty ? "Nothing added yet" : "\(plural(trip.costs.count, "cost")) added").font(.subheadline.weight(.medium))
                Spacer()
                Text(trip.balanceWords(mine)).font(.footnote)
                Text(money(abs(mine), trip.currency)).font(.system(size: 29, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
            }
            .foregroundStyle(Color.ink).padding(16)
            .frame(maxWidth: .infinity, alignment: .leading).frame(height: 186)
            .background(LinearGradient(colors: [Color(0xFFE3A3), Color(0xFFC2A6)], startPoint: .top, endPoint: .bottom), in: .rect(cornerRadius: 28))
        }
        .buttonStyle(.plain)
    }
}
