import SwiftUI

struct PlacesView: View {
    @Environment(Store.self) private var store
    let trip: Trip
    let friends: Friends
    let me: Member
    @State private var suggestion = ""

    private var iOrganize: Bool { me.role == "organizer" }

    var body: some View {
        let places = store.visiblePlaces(trip)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Where to?").font(.largeTitle.bold()).foregroundStyle(Color.ink).accessibilityAddTraits(.isHeader)
                    Text(places.isEmpty ? "No places yet. Suggest the first one." : "Vote for every place you'd be happy with.").foregroundStyle(Color.muted)
                }
                .padding(.horizontal, 4)
                ForEach(places) { card($0) }
                HStack {
                    TextField("Suggest a place", text: $suggestion).textInputAutocapitalization(.words).submitLabel(.done).onSubmit(add)
                        .onChange(of: suggestion) { suggestion = String(suggestion.prefix(60)) }
                        .padding(.leading, 16)
                    Button("Add this place", systemImage: "plus", action: add)
                        .labelStyle(.iconOnly).font(.title3.weight(.semibold)).foregroundStyle(Color.ink)
                        .frame(width: 44, height: 44).background(Color(0xE3EBF1), in: .circle)
                }
                .padding(8).card()
            }
            .padding(.horizontal, 16).padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.mist)
        .safeAreaInset(edge: .bottom) { nextStep(places) }
    }

    private func add() {
        let name = suggestion.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        store.addPlace(trip, name)
        suggestion = ""
    }

    @ViewBuilder private func nextStep(_ places: [Place]) -> some View {
        let ranked = places.sorted { $0.votes.count > $1.votes.count }
        let who = trip.organizerName(friends)
        if let chosen = trip.place {
            NextStep {
                words(chosen.name, "\(who) picked the place")
                if iOrganize { SmallButton(title: "Change") { store.setPlace(trip, nil) } }
            }
        } else if let lead = ranked.first, !lead.votes.isEmpty, ranked.count == 1 || lead.votes.count > ranked[1].votes.count {
            let votes = plural(lead.votes.count, "vote")
            NextStep {
                words("\(lead.name) is ahead", iOrganize ? votes : "\(votes). \(who) picks the final place.")
                if iOrganize { SmallButton(title: "Pick this") { store.setPlace(trip, lead) } }
            }
        }
    }

    private func words(_ title: String, _ note: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.headline).foregroundStyle(Color.ink).lineLimit(1)
            Text(note).font(.subheadline).foregroundStyle(Color(0x30475A))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func card(_ place: Place) -> some View {
        let voted = place.votes.contains { $0.memberId == me.id }
        let by = friends[place.suggestedBy]
        return ZStack(alignment: .bottom) {
            Picture(name: Cover.of(trip.cover).image)
            Scrim(from: 0.2, strength: 0.78)
            HStack(alignment: .bottom, spacing: 10) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(place.name).font(.system(size: 28, weight: .bold)).tracking(-0.6).lineLimit(2)
                    Text(by.isMe ? "Your suggestion" : "\(by.name)'s suggestion").font(.subheadline)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 6) {
                    Avatars(friends: place.votes.map { friends[$0.memberId] }, size: 32, most: 4)
                    Text(place.votes.isEmpty ? "No votes yet" : plural(place.votes.count, "vote")).font(.footnote.weight(.semibold))
                }
            }
            .foregroundStyle(.white).padding(.horizontal, 20).padding(.bottom, 18)
        }
        .frame(height: 200)
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 8) {
                if iOrganize || by.isMe {
                    Menu {
                        if iOrganize, trip.placeId != place.id { Button("Make this the place", systemImage: "checkmark") { store.setPlace(trip, place) } }
                        Button("Remove suggestion", systemImage: "trash", role: .destructive) { store.deletePlace(trip, place) }
                    } label: {
                        Image(systemName: "ellipsis").font(.headline).foregroundStyle(.white).frame(width: 44, height: 44)
                    }
                    .glassEffect(.clear.tint(Color(0x0A1C2C).opacity(0.4)).interactive(), in: .circle)
                    .accessibilityLabel("More options for \(place.name)")
                }
                Button { store.toggleVote(trip, place, me) } label: {
                    Label(voted ? "Voted" : "Vote", systemImage: voted ? "heart.fill" : "heart")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(voted ? Color(0xC2304A) : .white)
                        .padding(.horizontal, 14).frame(height: 44)
                }
                .buttonStyle(.plain)
                .glassEffect(voted ? .regular.tint(.white.opacity(0.9)).interactive() : .clear.tint(Color(0x0A1C2C).opacity(0.4)).interactive(), in: .capsule)
                .accessibilityLabel(voted ? "Remove your vote for \(place.name)" : "Vote for \(place.name)")
                .sensoryFeedback(.selection, trigger: voted)
            }
            .padding(12)
        }
        .clipShape(.rect(cornerRadius: 32))
        .shadow(color: Color.ink.opacity(0.14), radius: 14, y: 8)
    }
}
