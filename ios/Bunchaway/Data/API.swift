import Foundation
import Supabase

/// Every request the app makes. The database decides what each person may see and change.
enum API {
    private static func setting(_ key: String) -> String { Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "" }
    static let isConfigured = !setting("SupabaseHost").isEmpty && !setting("SupabaseKey").isEmpty

    static let client = SupabaseClient(
        supabaseURL: URL(string: "https://\(setting("SupabaseHost").isEmpty ? "not-set-up.invalid" : setting("SupabaseHost"))")!,
        supabaseKey: setting("SupabaseKey").isEmpty ? "not-set-up" : setting("SupabaseKey"),
        options: .init(auth: .init(emitLocalSessionAsInitialSession: true))
    )

    static var userId: String? { client.auth.currentUser?.id.uuidString.lowercased() }

    // "places" needs its link named, because a trip also points at the place that was picked.
    private static let tripColumns = "*,members:trip_members(*,free_days(day)),places!places_trip_id_fkey(*,votes:place_votes(member_id)),costs(*,shares:cost_shares(member_id,share_cents)),payments(*)"

    static func trips() async throws -> [Trip] {
        try await client.from("trips").select(tripColumns).order("created_at", ascending: true).execute().value
    }

    static func sums(_ tripId: String) async throws -> TripSums {
        async let balances: [Balance] = client.rpc("trip_balances", params: ["p_trip": tripId]).execute().value
        async let settlements: [Settlement] = client.rpc("trip_settlements", params: ["p_trip": tripId]).execute().value
        async let dates: [DateOption] = client.rpc("trip_best_dates", params: ["p_trip": tripId]).execute().value
        return try await TripSums(balances: balances, settlements: settlements, bestDates: dates)
    }

    // MARK: Trips

    private struct Created: Decodable { let id: String }

    static func createTrip(name: String, cover: String, nights: Int) async throws -> String {
        let params: [String: AnyJSON] = ["p_name": .string(name), "p_cover": .string(cover), "p_nights": .integer(nights)]
        let trip: Created = try await client.rpc("create_trip", params: params).execute().value
        return trip.id
    }

    static func editTrip(_ id: String, name: String, cover: String, nights: Int) async throws {
        try await updateTrip(id, ["name": .string(name), "cover": .string(cover), "nights": .integer(nights)])
    }

    static func setStart(_ id: String, _ day: String?) async throws {
        try await updateTrip(id, ["start_date": day.map { .string($0) } ?? .null])
    }

    static func setPlace(_ id: String, _ placeId: String?) async throws {
        try await updateTrip(id, ["place_id": placeId.map { .string($0) } ?? .null])
    }

    private static func updateTrip(_ id: String, _ values: [String: AnyJSON]) async throws {
        try await client.from("trips").update(values, returning: .minimal).eq("id", value: id).execute()
    }

    static func preview(_ code: String) async throws -> TripPreview? {
        let found: [TripPreview] = try await client.rpc("preview_trip", params: ["p_code": code]).execute().value
        return found.first
    }

    static func join(_ code: String) async throws -> String {
        let trip: Created = try await client.rpc("join_trip", params: ["p_code": code]).execute().value
        return trip.id
    }

    static func leave(_ id: String) async throws { try await client.rpc("leave_trip", params: ["p_trip": id]).execute() }
    static func removeMember(_ id: String) async throws { try await client.rpc("remove_member", params: ["p_member": id]).execute() }

    // MARK: Dates and places

    static func setFree(_ trip: String, _ member: String, _ day: String, _ free: Bool) async throws {
        if free {
            try await insert("free_days", ["trip_id": .string(trip), "member_id": .string(member), "day": .string(day)])
        } else {
            try await client.from("free_days").delete(returning: .minimal).eq("member_id", value: member).eq("day", value: day).execute()
        }
    }

    static func addPlace(_ trip: String, _ name: String) async throws {
        try await client.rpc("add_place", params: ["p_trip": trip, "p_name": name]).execute()
    }

    static func setVote(_ trip: String, _ place: String, _ member: String, _ on: Bool) async throws {
        if on {
            try await insert("place_votes", ["trip_id": .string(trip), "place_id": .string(place), "member_id": .string(member)])
        } else {
            try await client.from("place_votes").delete(returning: .minimal).eq("place_id", value: place).eq("member_id", value: member).execute()
        }
    }

    // MARK: Costs

    static func addCost(_ trip: String, what: String, cents: Int, paidBy: String, split: [String]) async throws {
        let params: [String: AnyJSON] = [
            "p_trip": .string(trip), "p_what": .string(what), "p_amount_cents": .integer(cents),
            "p_paid_by": .string(paidBy), "p_split": .array(split.map { .string($0) }),
        ]
        try await client.rpc("add_cost", params: params).execute()
    }

    static func addPayment(_ trip: String, _ payment: Settlement, recordedBy: String) async throws {
        try await insert("payments", [
            "trip_id": .string(trip), "from_member": .string(payment.from), "to_member": .string(payment.to),
            "amount_cents": .integer(payment.amountCents), "recorded_by": .string(recordedBy),
        ])
    }

    // MARK: People

    private struct Profile: Decodable {
        let name: String
        enum CodingKeys: String, CodingKey { case name = "display_name" }
    }

    private struct Block: Decodable {
        let id: String
        enum CodingKeys: String, CodingKey { case id = "blocked_id" }
    }

    static func myName(_ userId: String) async throws -> String {
        let me: Profile = try await client.from("profiles").select("display_name").eq("id", value: userId).single().execute().value
        return me.name
    }

    static func rename(_ userId: String, _ name: String) async throws {
        try await client.from("profiles").update(["display_name": name], returning: .minimal).eq("id", value: userId).execute()
    }

    static func blocked() async throws -> Set<String> {
        let blocks: [Block] = try await client.from("blocks").select("blocked_id").execute().value
        return Set(blocks.map(\.id))
    }

    static func block(_ userId: String) async throws { try await insert("blocks", ["blocked_id": .string(userId)]) }

    static func unblock(_ userId: String) async throws {
        try await client.from("blocks").delete(returning: .minimal).eq("blocked_id", value: userId).execute()
    }

    static func report(_ userId: String, trip: String, reason: String) async throws {
        try await insert("reports", ["reported_id": .string(userId), "trip_id": .string(trip), "reason": .string(reason)])
    }

    static func deleteAccount() async throws {
        try await client.rpc("delete_my_account").execute()
        try? await client.auth.signOut(scope: .local)
    }

    // MARK: Helpers

    private static func insert(_ table: String, _ values: [String: AnyJSON]) async throws {
        try await client.from(table).insert(values, returning: .minimal).execute()
    }

    static func delete(_ table: String, _ id: String) async throws {
        try await client.from(table).delete(returning: .minimal).eq("id", value: id).execute()
    }
}
