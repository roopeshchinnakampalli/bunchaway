import SwiftUI

extension Trip {
    var subtitle: String {
        let dates = startDate.map { Day.range($0, nights: nights) } ?? "\(plural(nights, "night")), dates not set"
        return [dates, place?.name].compactMap(\.self).joined(separator: ", ")
    }
}

struct TripsView: View {
    @Environment(Store.self) private var store
    @State private var path: [Route] = []
    @State private var sheet: Sheet?

    private enum Sheet: String, Identifiable { case create, join, account; var id: String { rawValue } }

    var body: some View {
        NavigationStack(path: $path) {
            content
                .safeAreaInset(edge: .bottom) {
                    Button { sheet = .join } label: { Text("Join with a code").font(.headline).padding(.horizontal, 12).frame(minHeight: 36) }
                        .buttonStyle(.glass)
                        .padding(.bottom, 8)
                }
                .background {
                    ZStack { Picture(name: Cover.of(store.trips?.first?.cover ?? "lake").soft); Color(0x06263A).opacity(0.32) }.ignoresSafeArea()
                }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Text("Trips").font(.largeTitle.bold()).foregroundStyle(.white).fixedSize().accessibilityAddTraits(.isHeader)
                    }
                    .sharedBackgroundVisibility(.hidden)
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button("Your account", systemImage: "person") { sheet = .account }
                        Button("Start a trip", systemImage: "plus") { sheet = .create }
                    }
                }
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .trip(let id): WithTrip(id: id, path: $path) { TripView(trip: $0, path: $path) }
                    case .people(let id): WithTrip(id: id, path: $path) { PeopleView(trip: $0) }
                    case .settle(let id): WithTrip(id: id, path: $path) { SettleView(trip: $0) }
                    }
                }
                .task { await store.keepFresh() }
        }
        .sheet(item: $sheet) { which in
            switch which {
            case .create: TripForm(trip: nil) { path = [.trip($0), .people($0)] }
            case .join: JoinView { path = [.trip($0)] }
            case .account: AccountView()
            }
        }
        .onChange(of: store.pendingCode, initial: true) { if store.pendingCode != nil { sheet = .join } }
        #if DEBUG
        .onAppear {
            // "-screen people" and so on, for checking one screen at a time with "-demo"
            switch UserDefaults.standard.string(forKey: "screen") {
            case nil, "trips": break
            case "create": sheet = .create
            case "join": sheet = .join
            case "account": sheet = .account
            case "people": path = [.trip("demo"), .people("demo")]
            case "settle": path = [.trip("demo"), .settle("demo")]
            default: path = [.trip("demo")]
            }
        }
        #endif
    }

    @ViewBuilder private var content: some View {
        if let trips = store.trips {
            if trips.isEmpty {
                VStack(spacing: 12) {
                    Text("Where to first?").font(.largeTitle.bold())
                    Text("Start a trip and invite your friends, or join one with a code.")
                    BigButton(title: "Start a trip") { sheet = .create }.padding(.top, 12)
                }
                .multilineTextAlignment(.center).foregroundStyle(.white).padding(32)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 14) {
                        ForEach(trips) { trip in
                            Button { path = [.trip(trip.id)] } label: { TripCard(trip: trip, friends: Friends(trip, me: store.userId)) }
                                .buttonStyle(.plain)
                                .containerRelativeFrame(.horizontal) { width, _ in width * (trips.count > 1 ? 0.88 : 1) }
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
                .contentMargins(.horizontal, 20, for: .scrollContent)
                .padding(.vertical, 14)
            }
        } else {
            LoadingView()
        }
    }
}

private struct TripCard: View {
    let trip: Trip
    let friends: Friends

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Picture(name: Cover.of(trip.cover).image)
            Scrim()
            VStack(alignment: .leading, spacing: 6) {
                Text(trip.name).font(.system(size: 38, weight: .bold)).tracking(-1)
                Text(trip.subtitle).font(.body)
                HStack(spacing: 12) {
                    Avatars(friends: friends.here, size: 38, most: 4)
                    Text(friends.here.count == 1 ? "Just you so far" : "\(friends.here.count) people").font(.subheadline.weight(.semibold))
                }
                .padding(.top, 10)
            }
            .foregroundStyle(.white).multilineTextAlignment(.leading).padding(24)
        }
        .clipShape(.rect(cornerRadius: 40))
        .shadow(color: Color(0x06263A).opacity(0.35), radius: 20, y: 14)
        .contentShape(.rect(cornerRadius: 40))
    }
}

struct LoadingView: View {
    @Environment(Store.self) private var store

    var body: some View {
        VStack(spacing: 14) {
            if store.loadFailed {
                Text("Couldn't load your trips.").font(.headline)
                SmallButton(title: "Try again") { Task { await store.refresh() } }
            } else {
                ProgressView().controlSize(.large)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Shows a screen about one trip and keeps it up to date while it's open. Goes back if the trip is gone.
private struct WithTrip<Content: View>: View {
    @Environment(Store.self) private var store
    let id: String
    @Binding var path: [Route]
    @ViewBuilder let content: (Trip) -> Content

    var body: some View {
        Group {
            if let trip = store.trip(id) { content(trip) } else { LoadingView().background(Color.mist) }
        }
        .task { await store.keepFresh(id) }
        .onChange(of: store.trips != nil && store.trip(id) == nil) { _, gone in if gone { path = [] } }
    }
}

/// Starts a trip, or edits one.
struct TripForm: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let trip: Trip?
    var done: (String) -> Void = { _ in }
    @State private var name = ""
    @State private var cover = Cover.beach
    @State private var nights = 3
    @State private var missing = false

    init(trip: Trip?, done: @escaping (String) -> Void = { _ in }) {
        self.trip = trip
        self.done = done
        if let trip {
            _name = State(initialValue: trip.name)
            _cover = State(initialValue: .of(trip.cover))
            _nights = State(initialValue: trip.nights)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                Text("Name your trip").font(.headline).foregroundStyle(.white).padding(.top, 30)
                TextField("", text: $name, prompt: Text("Beach week").foregroundStyle(.white.opacity(0.75)))
                    .font(.system(size: 34, weight: .bold)).multilineTextAlignment(.center).foregroundStyle(.white)
                    .submitLabel(.done)
                    .padding(.horizontal, 14).padding(.vertical, 16)
                    .glassEffect(.clear.tint(Color(0x0A1C2C).opacity(0.35)), in: .rect(cornerRadius: 24))
                    .accessibilityLabel("Trip name")
                    .onChange(of: name) { name = String(name.prefix(40)); missing = false }
                if missing {
                    Text("Give your trip a name first").font(.subheadline.weight(.semibold)).foregroundStyle(Color.danger)
                        .padding(.horizontal, 16).padding(.vertical, 8).background(.white, in: .capsule)
                }
                Spacer()
                VStack(alignment: .leading, spacing: 20) {
                    Text("Cover").font(.headline).padding(.horizontal, 20)
                    ScrollView(.horizontal) {
                        HStack(spacing: 14) {
                            ForEach(Cover.allCases) { option in
                                Button { cover = option } label: {
                                    VStack(spacing: 8) {
                                        Picture(name: option.image)
                                            .frame(width: 70, height: 88).clipShape(.rect(cornerRadius: 20))
                                            .padding(4)
                                            .overlay { if option == cover { RoundedRectangle(cornerRadius: 24).strokeBorder(Color.lagoon, lineWidth: 3) } }
                                        Text(option.label).font(.footnote.weight(option == cover ? .semibold : .regular))
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(option == cover ? .isSelected : [])
                            }
                        }
                    }
                    .scrollIndicators(.hidden).contentMargins(.horizontal, 20, for: .scrollContent)
                    Stepper(value: $nights, in: 1...30) {
                        HStack { Text("Nights").font(.headline); Spacer(); Text("\(nights)").font(.title3.weight(.semibold)).padding(.trailing, 10) }
                    }
                    .padding(.horizontal, 20)
                    BigButton(title: trip == nil ? "Create trip" : "Save changes", busy: store.busy, action: save).padding(.horizontal, 20)
                }
                .foregroundStyle(Color.ink)
                .padding(.vertical, 22)
                .background(.white.opacity(0.94), in: .rect(cornerRadius: 34))
                .padding(.horizontal, -10)
            }
            .padding(.horizontal, 20).padding(.bottom, 8)
            .background {
                ZStack { Picture(name: cover.image); Color(0x061E30).opacity(0.28) }.ignoresSafeArea()
                    .animation(.easeInOut(duration: 0.3), value: cover)
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
        }
        .overlay(alignment: .top) { SheetNotice() }
    }

    private func save() {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { missing = true; return }
        if let trip {
            store.editTrip(trip, name: clean, cover: cover.rawValue, nights: nights) { dismiss() }
        } else {
            store.createTrip(name: clean, cover: cover.rawValue, nights: nights) { id in dismiss(); done(id) }
        }
    }
}

/// Problems shown inside a sheet, which would otherwise cover the message.
struct SheetNotice: View {
    @Environment(Store.self) private var store

    var body: some View {
        if let notice = store.notice {
            Text(notice).font(.headline).foregroundStyle(Color.ink)
                .padding(.horizontal, 22).padding(.vertical, 13)
                .background(.white, in: .rect(cornerRadius: 24)).shadow(radius: 10, y: 4)
                .padding(.horizontal, 20).padding(.top, 60)
        }
    }
}

struct JoinView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let done: (String) -> Void
    @State private var code = ""
    @State private var found: TripPreview?
    @State private var looking = false
    @State private var wrong: String?
    @FocusState private var typing: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Got a code?").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    Text("Type the 6 characters your friend sent you.")
                    TextField("", text: $code, prompt: Text("ABC234").foregroundStyle(Color.muted.opacity(0.45)))
                        .font(.system(size: 38, weight: .bold)).tracking(8).multilineTextAlignment(.center)
                        .foregroundStyle(Color.ink)
                        .textInputAutocapitalization(.characters).autocorrectionDisabled().focused($typing)
                        .padding(.vertical, 18).background(.white.opacity(0.94), in: .rect(cornerRadius: 28))
                        .accessibilityLabel("Invite code")
                        .onChange(of: code) { code = InviteCode.clean(code) }
                    if let found {
                        ZStack(alignment: .bottomLeading) {
                            Picture(name: Cover.of(found.cover).image)
                            Scrim()
                            VStack(alignment: .leading, spacing: 6) {
                                Text(found.name).font(.system(size: 30, weight: .bold))
                                Text(alreadyIn(found.memberNames)).font(.subheadline)
                            }
                            .padding(22)
                        }
                        .frame(height: 260).clipShape(.rect(cornerRadius: 36))
                        BigButton(title: "Join trip", busy: store.busy) {
                            store.join(code) { id in dismiss(); done(id) }
                        }
                    } else if looking {
                        ProgressView().tint(.white).frame(maxWidth: .infinity)
                    } else if let wrong {
                        Text(wrong).font(.headline)
                    }
                }
                .foregroundStyle(.white).padding(20)
            }
            .background {
                ZStack { Picture(name: Cover.of(found?.cover ?? "camping").soft); Color(0x06263A).opacity(0.52) }.ignoresSafeArea()
            }
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() }.tint(.white) } }
        }
        .overlay(alignment: .top) { SheetNotice() }
        .onAppear {
            if let pending = store.pendingCode { code = pending; store.pendingCode = nil } else { typing = true }
        }
        .task(id: code) { await look() }
    }

    private func look() async {
        (found, wrong) = (nil, nil)
        guard code.count == 6 else { return }
        looking = true
        defer { looking = false }
        do {
            let trip = try await API.preview(code)
            guard !Task.isCancelled else { return }
            found = trip
            if trip == nil { wrong = "That code doesn't match a trip. Check it with your friend." } else { typing = false }
        } catch {
            if !Task.isCancelled { wrong = store.explain(error) }
        }
    }

    private func alreadyIn(_ names: [String]) -> String {
        switch names.count {
        case 0: ""
        case 1: "\(names[0]) is already in"
        case 2...4: "\(names.dropLast().joined(separator: ", ")) and \(names.last ?? "") are already in"
        default: "\(names.prefix(3).joined(separator: ", ")) and \(names.count - 3) more are already in"
        }
    }
}

struct AccountView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var deleting = false

    private var blockedPeople: [Member] {
        var seen = Set<String>()
        return (store.trips ?? []).flatMap(\.everyone).filter { $0.userId.map { store.blocked.contains($0) && seen.insert($0).inserted } ?? false }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name your friends see") {
                    TextField("Your name", text: $name).textContentType(.name).onChange(of: name) { name = String(name.prefix(40)) }
                    let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !clean.isEmpty, clean != store.name { Button("Save name") { store.rename(clean) }.disabled(store.busy) }
                }
                if !blockedPeople.isEmpty {
                    Section("Blocked people") {
                        ForEach(blockedPeople) { person in
                            HStack { Text(person.name); Spacer(); Button("Unblock") { if let id = person.userId { store.unblock(id) } } }
                        }
                    }
                }
                Section { Button("Sign out") { dismiss(); store.signOut() } }
                Section {
                    Button("Delete account", role: .destructive) { deleting = true }
                }
            }
            .navigationTitle("Your account")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .alert("Delete your account?", isPresented: $deleting) {
                Button("Delete account", role: .destructive) { dismiss(); store.deleteAccount() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your name, votes and free days are deleted right away and can't be brought back. Costs you're part of stay, under \"Former member\", so your friends' sums still add up.")
            }
        }
        .overlay(alignment: .top) { SheetNotice() }
        .onChange(of: store.name, initial: true) { name = store.name }
    }
}
