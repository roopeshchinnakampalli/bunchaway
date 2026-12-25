import Foundation

struct Trip: Codable, Identifiable, Hashable {
    let id: String
    var name: String
    var cover: String
    var nights: Int
    var currency: String
    var inviteCode: String
    var startDate: String?
    var placeId: String?
    var everyone: [Member]
    var places: [Place]
    var costs: [Cost]
    var payments: [Payment]

    enum CodingKeys: String, CodingKey {
        case id, name, cover, nights, currency, places, costs, payments
        case inviteCode = "invite_code"
        case startDate = "start_date"
        case placeId = "place_id"
        case everyone = "members"
    }

    /// The people on the trip now, longest-standing first. `everyone` also has those who left.
    var people: [Member] { everyone.filter { $0.leftAt == nil }.sorted { ($0.joinedAt, $0.id) < ($1.joinedAt, $1.id) } }
    var organizer: Member? { people.first { $0.role == "organizer" } }
    var place: Place? { places.first { $0.id == placeId } }

    func me(_ userId: String?) -> Member? { people.first { $0.userId == userId } }
    func member(_ id: String) -> Member? { everyone.first { $0.id == id } }
}

struct Member: Codable, Identifiable, Hashable {
    let id: String
    var userId: String?
    var name: String
    var role: String
    var joinedAt: String
    var leftAt: String?
    var freeDays: [FreeDay]

    enum CodingKeys: String, CodingKey {
        case id, name, role
        case userId = "user_id"
        case joinedAt = "joined_at"
        case leftAt = "left_at"
        case freeDays = "free_days"
    }

    func isFree(_ day: String) -> Bool { freeDays.contains { $0.day == day } }
}

struct FreeDay: Codable, Hashable { let day: String }

struct Place: Codable, Identifiable, Hashable {
    let id: String
    var name: String
    var suggestedBy: String
    var createdAt: String
    var votes: [Vote]

    enum CodingKeys: String, CodingKey {
        case id, name, votes
        case suggestedBy = "suggested_by"
        case createdAt = "created_at"
    }
}

struct Vote: Codable, Hashable {
    let memberId: String
    enum CodingKeys: String, CodingKey { case memberId = "member_id" }
}

struct Cost: Codable, Identifiable, Hashable {
    let id: String
    var what: String
    var amountCents: Int
    var paidBy: String
    var addedBy: String
    var createdAt: String
    var shares: [Share]

    enum CodingKeys: String, CodingKey {
        case id, what, shares
        case amountCents = "amount_cents"
        case paidBy = "paid_by"
        case addedBy = "added_by"
        case createdAt = "created_at"
    }
}

struct Share: Codable, Hashable {
    let memberId: String
    let cents: Int
    enum CodingKeys: String, CodingKey {
        case memberId = "member_id"
        case cents = "share_cents"
    }
}

struct Payment: Codable, Identifiable, Hashable {
    let id: String
    var from: String
    var to: String
    var amountCents: Int
    var recordedBy: String
    var createdAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case from = "from_member"
        case to = "to_member"
        case amountCents = "amount_cents"
        case recordedBy = "recorded_by"
        case createdAt = "created_at"
    }
}

struct Balance: Codable, Hashable {
    let memberId: String
    let name: String
    let cents: Int
    enum CodingKeys: String, CodingKey {
        case name
        case memberId = "member_id"
        case cents = "net_cents"
    }
}

struct Settlement: Codable, Hashable {
    let from: String
    let to: String
    let amountCents: Int
    enum CodingKeys: String, CodingKey {
        case from = "from_member"
        case to = "to_member"
        case amountCents = "amount_cents"
    }
}

struct DateOption: Codable, Hashable {
    let start: String
    let end: String
    let freeMembers: [String]
    enum CodingKeys: String, CodingKey {
        case start = "start_date"
        case end = "end_date"
        case freeMembers = "free_members"
    }
}

struct TripPreview: Codable, Hashable {
    let name: String
    let cover: String
    let nights: Int
    let memberNames: [String]
    enum CodingKeys: String, CodingKey {
        case name, cover, nights
        case memberNames = "member_names"
    }
}

/// What the database works out for one trip.
struct TripSums {
    var balances: [Balance] = []
    var settlements: [Settlement] = []
    var bestDates: [DateOption] = []
}

/// Calendar days, kept as "2027-04-15" so that time zones can't move them.
enum Day {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = .current
        calendar.firstWeekday = Calendar.current.firstWeekday
        return calendar
    }()

    static func date(_ day: String) -> Date {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return .now }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)) ?? .now
    }

    static func string(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func adding(_ days: Int, to day: String) -> String {
        string(calendar.date(byAdding: .day, value: days, to: date(day)) ?? .now)
    }

    static func number(_ day: String) -> Int { calendar.component(.day, from: date(day)) }

    static func range(_ start: String, nights: Int) -> String {
        let first = date(start), last = date(adding(nights, to: start))
        let short = Date.FormatStyle.dateTime.month(.abbreviated).day()
        return calendar.isDate(first, equalTo: last, toGranularity: .month)
            ? "\(first.formatted(short)) to \(calendar.component(.day, from: last))"
            : "\(first.formatted(short)) to \(last.formatted(short))"
    }
}

// Wording and sums shared by the screens

func plural(_ count: Int, _ word: String) -> String { "\(count) \(word)\(count == 1 ? "" : "s")" }

func money(_ cents: Int, _ currency: String) -> String {
    (Decimal(cents) / 100).formatted(.currency(code: currency))
}

/// "12.5" or "12,50" in cents, or nil when it isn't an amount between one cent and 999,999.99.
func parseCents(_ text: String) -> Int? {
    let clean = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
    guard clean.wholeMatch(of: /\d{0,6}(\.\d{0,2})?/) != nil else { return nil }
    let parts = clean.split(separator: ".", omittingEmptySubsequences: false)
    let whole = Int(parts.first ?? "") ?? 0
    let rest = parts.count > 1 ? Int(parts[1].padding(toLength: 2, withPad: "0", startingAt: 0)) ?? 0 : 0
    let cents = whole * 100 + rest
    return cents > 0 ? cents : nil
}

/// An even split. Leftover cents go to the first people, one each, exactly as the database does it.
func evenShares(_ cents: Int, _ count: Int) -> [Int] {
    (0..<count).map { cents / count + ($0 < cents % count ? 1 : 0) }
}

/// Just enough letters of each name to tell people apart: Maya and Mia are "Ma" and "Mi", not both "M".
/// Stops at three letters, which is what fits in a circle.
func initials(_ names: [String]) -> [String] {
    names.enumerated().map { index, name in
        let others = names.enumerated().filter { $0.offset != index }.map { $0.element.lowercased() }
        let length = (1...3).first { n in !others.contains { $0.prefix(n) == name.lowercased().prefix(n) } } ?? 3
        let letters = name.prefix(length).trimmingCharacters(in: .whitespaces)
        return letters.prefix(1).uppercased() + letters.dropFirst()
    }
}
