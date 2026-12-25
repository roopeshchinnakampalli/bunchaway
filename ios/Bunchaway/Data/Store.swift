import AuthenticationServices
import Observation
import SwiftUI

@MainActor @Observable
final class Store {
    enum Access { case loading, signedOut, signedIn }

    private(set) var access = Access.loading
    private(set) var userId: String?
    private(set) var name = ""
    /// Nil until the first load.
    private(set) var trips: [Trip]?
    private(set) var sums: [String: TripSums] = [:]
    private(set) var blocked: Set<String> = []
    private(set) var loadFailed = false
    private(set) var busy = false

    /// A short message at the top of the screen.
    var notice: String?
    /// A code from an invite link or typed before signing in.
    var pendingCode: String?

    // A reload that started before a change was made would undo it on screen, so it's dropped.
    @ObservationIgnored private var changes = 0
    @ObservationIgnored private var saving = 0
    @ObservationIgnored private var isDemo = false

    func start() async {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demo") {
            isDemo = true
            (userId, name, trips, sums) = Demo.everything
            access = .signedIn
            return
        }
        #endif
        guard API.isConfigured else { access = .signedOut; return }
        for await (_, session) in API.client.auth.authStateChanges {
            let id = session?.user.id.uuidString.lowercased()
            if id != userId {
                (userId, name, trips, sums, blocked, loadFailed) = (id, "", nil, [:], [], false)
            }
            access = id == nil ? .signedOut : .signedIn
            if id != nil, trips == nil { await refresh() }
        }
    }

    func trip(_ id: String) -> Trip? { trips?.first { $0.id == id } }

    // MARK: Signing in and out

    func finishApple(_ authorization: ASAuthorization, nonce: String) {
        work { try await AppleSignIn.finish(authorization, nonce: nonce) }
    }

    #if DEBUG
    /// Needs anonymous sign-ins switched on in Supabase.
    func signInForTesting() { work { _ = try await API.client.auth.signInAnonymously() } }
    #endif

    func signOut() { work { try await API.client.auth.signOut(scope: .local) } }
    func deleteAccount() { work { try await API.deleteAccount() } }

    // MARK: Loading

    func refresh(_ openTrip: String? = nil) async {
        guard !isDemo, let userId else { return }
        let before = changes
        do {
            let loaded = try await API.trips()
            var worked: TripSums?
            if let openTrip, loaded.contains(where: { $0.id == openTrip }) { worked = try await API.sums(openTrip) }
            if name.isEmpty {
                await AppleSignIn.saveName(for: userId)
                name = try await API.myName(userId)
                blocked = try await API.blocked()
            }
            if before == changes, saving == 0, userId == self.userId {
                trips = loaded
                if let openTrip, let worked { sums[openTrip] = worked }
            }
            loadFailed = false
        } catch {
            if !Task.isCancelled { loadFailed = true }
        }
    }

    /// Reloads now and every 15 seconds, for as long as the screen that asked is showing.
    func keepFresh(_ tripId: String? = nil) async {
        while !Task.isCancelled {
            await refresh(tripId)
            try? await Task.sleep(for: .seconds(15))
        }
    }

    // MARK: Trips

    func createTrip(name: String, cover: String, nights: Int, done: @escaping (String) -> Void) {
        work {
            let id = try await API.createTrip(name: name, cover: cover, nights: nights)
            await self.refresh(id)
            done(id)
        }
    }

    func editTrip(_ trip: Trip, name: String, cover: String, nights: Int, done: @escaping () -> Void) {
        work {
            try await API.editTrip(trip.id, name: name, cover: cover, nights: nights)
            await self.refresh(trip.id)
            done()
        }
    }

    func join(_ code: String, done: @escaping (String) -> Void) {
        work {
            let id = try await API.join(code)
            await self.refresh(id)
            done(id)
            self.notice = "You're in"
        }
    }

    func leave(_ trip: Trip, done: @escaping () -> Void) {
        work { try await API.leave(trip.id); done(); await self.refresh() }
    }

    func deleteTrip(_ trip: Trip, done: @escaping () -> Void) {
        work { try await API.delete("trips", trip.id); done(); await self.refresh() }
    }

    // MARK: Dates

    func toggleDay(_ trip: Trip, _ me: Member, _ day: String) {
        let free = !me.isFree(day)
        change(trip) { trip in
            guard let i = trip.everyone.firstIndex(where: { $0.id == me.id }) else { return }
            if free { trip.everyone[i].freeDays.append(FreeDay(day: day)) } else { trip.everyone[i].freeDays.removeAll { $0.day == day } }
        } save: { try await API.setFree(trip.id, me.id, day, free) }
    }

    func setStart(_ trip: Trip, _ day: String?) {
        change(trip) { $0.startDate = day } save: { try await API.setStart(trip.id, day) }
    }

    // MARK: Places

    func addPlace(_ trip: Trip, _ name: String) { change(trip) { _ in } save: { try await API.addPlace(trip.id, name) } }

    func deletePlace(_ trip: Trip, _ place: Place) {
        change(trip) { trip in
            trip.places.removeAll { $0.id == place.id }
            if trip.placeId == place.id { trip.placeId = nil }
        } save: { try await API.delete("places", place.id) }
    }

    func toggleVote(_ trip: Trip, _ place: Place, _ me: Member) {
        let on = !place.votes.contains { $0.memberId == me.id }
        change(trip) { trip in
            guard let i = trip.places.firstIndex(where: { $0.id == place.id }) else { return }
            if on { trip.places[i].votes.append(Vote(memberId: me.id)) } else { trip.places[i].votes.removeAll { $0.memberId == me.id } }
        } save: { try await API.setVote(trip.id, place.id, me.id, on) }
    }

    func setPlace(_ trip: Trip, _ place: Place?) {
        change(trip) { $0.placeId = place?.id } save: { try await API.setPlace(trip.id, place?.id) }
    }

    /// Places from people you blocked are hidden, unless the organizer picked one.
    func visiblePlaces(_ trip: Trip) -> [Place] {
        trip.places
            .filter { $0.id == trip.placeId || !blocked.contains(trip.member($0.suggestedBy)?.userId ?? "") }
            .sorted { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }
    }

    // MARK: Costs

    func addCost(_ trip: Trip, what: String, cents: Int, paidBy: String, split: [String], done: @escaping () -> Void) {
        work {
            try await API.addCost(trip.id, what: what, cents: cents, paidBy: paidBy, split: split)
            await self.refresh(trip.id)
            done()
            self.notice = "Cost added"
        }
    }

    func deleteCost(_ trip: Trip, _ cost: Cost) { change(trip) { _ in } save: { try await API.delete("costs", cost.id) } }
    func undoPayment(_ trip: Trip, _ payment: Payment) { change(trip) { _ in } save: { try await API.delete("payments", payment.id) } }

    func markPaid(_ trip: Trip, _ payment: Settlement, _ me: Member) {
        change(trip) { _ in } save: { try await API.addPayment(trip.id, payment, recordedBy: me.id) }
    }

    // MARK: People

    func rename(_ newName: String) {
        guard let userId else { return }
        work {
            try await API.rename(userId, newName)
            self.name = newName
            await self.refresh()
            self.notice = "Name saved"
        }
    }

    func removeMember(_ trip: Trip, _ member: Member) {
        change(trip) { _ in } save: {
            try await API.removeMember(member.id)
            self.notice = "\(member.name) was removed"
        }
    }

    func block(_ member: Member) {
        guard let id = member.userId else { return }
        work { try await API.block(id); self.blocked.insert(id); self.notice = "\(member.name) is blocked" }
    }

    func unblock(_ id: String) { work { try await API.unblock(id); self.blocked.remove(id) } }

    func report(_ trip: Trip, _ member: Member, _ reason: String) {
        guard let id = member.userId else { return }
        work { try await API.report(id, trip: trip.id, reason: reason); self.notice = "Report sent" }
    }

    // MARK: Plumbing

    /// One thing at a time, with the button waiting for it.
    private func work(_ block: @escaping () async throws -> Void) {
        guard !busy, !isDemo else { return }
        busy = true
        Task {
            do { try await block() } catch { notice = explain(error) }
            busy = false
        }
    }

    /// Shows the change at once, saves in the background, then loads what the server has.
    private func change(_ trip: Trip, preview: (inout Trip) -> Void, save: @escaping () async throws -> Void) {
        if let i = trips?.firstIndex(where: { $0.id == trip.id }) { preview(&trips![i]) }
        guard !isDemo else { return }
        changes += 1
        saving += 1
        Task {
            do { try await save() } catch { notice = explain(error) }
            saving -= 1
            if saving == 0 { await refresh(trip.id) }
        }
    }

    func explain(_ error: Error) -> String {
        if let friendly = error as? FriendlyError { return friendly.localizedDescription }
        let text = String(describing: error)
        if text.contains("invalid_code") { return "That code doesn't match a trip. Check it with your friend." }
        if text.contains("trip_full") { return "That trip is full. Trips hold up to 50 people." }
        if text.contains("too_many_places") { return "This trip already has 50 places. Remove one first." }
        if text.contains("not_in_trip") { return "Someone in that split just left the trip. Check who's in and try again." }
        if text.contains("not_a_member") || text.contains("not_allowed") { return "You can't do that on this trip anymore." }
        if error is URLError { return "You're offline. Check your connection and try again." }
        return "That didn't work. Try again."
    }
}
