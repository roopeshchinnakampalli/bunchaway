#if DEBUG
import Foundation

/// A made-up trip for checking the screens without a server. Debug builds only: launch with "-demo".
enum Demo {
    static var everything: (String?, String, [Trip]?, [String: TripSums]) {
        func days(_ month: Int, _ days: [Int]) -> [FreeDay] { days.map { FreeDay(day: String(format: "2027-%02d-%02d", month, $0)) } }
        func member(_ id: String, _ name: String, _ order: Int, _ free: [Int]) -> Member {
            Member(id: id, userId: "u-\(id)", name: name, role: order == 1 ? "organizer" : "member", joinedAt: "\(order)", leftAt: nil, freeDays: days(4, free))
        }
        func place(_ id: String, _ name: String, _ by: String, _ votes: [String]) -> Place {
            Place(id: id, name: name, suggestedBy: by, createdAt: id, votes: votes.map(Vote.init))
        }
        func cost(_ id: String, _ what: String, _ cents: Int, _ by: String, _ split: [String]) -> Cost {
            Cost(id: id, what: what, amountCents: cents, paidBy: by, addedBy: by, createdAt: id,
                 shares: zip(split, evenShares(cents, split.count)).map { Share(memberId: $0, cents: $1) })
        }
        let all = ["you", "maya", "dev", "sofia", "mia"]
        let trip = Trip(
            id: "demo", name: "Spring getaway", cover: "countryside", nights: 3, currency: "USD", inviteCode: "SPRNG7",
            startDate: nil, placeId: nil,
            everyone: [
                member("you", "Ana", 1, [16, 17, 18]),
                member("maya", "Maya", 2, Array(8...12) + Array(15...20) + Array(22...26)),
                member("dev", "Dev", 3, Array(9...11) + Array(14...19) + Array(23...25)),
                member("sofia", "Sofia", 4, Array(1...4) + Array(15...18) + Array(22...30)),
                member("mia", "Mia", 5, Array(10...18) + [24, 25]),
            ],
            places: [
                place("1", "Acadia", "maya", ["maya", "sofia", "mia"]),
                place("2", "Outer Banks", "dev", ["dev", "mia"]),
                place("3", "Shenandoah", "you", ["you", "maya"]),
            ],
            costs: [
                cost("1", "Van deposit", 25000, "maya", all),
                cost("2", "Planning dinner", 14000, "you", all),
                cost("3", "Park passes", 6000, "dev", ["you", "dev", "sofia", "mia"]),
            ],
            payments: []
        )
        let sums = TripSums(
            balances: [("you", 4700), ("maya", 17200), ("dev", -3300), ("sofia", -9300), ("mia", -9300)].map { Balance(memberId: $0.0, name: $0.0, cents: $0.1) },
            settlements: [
                Settlement(from: "mia", to: "maya", amountCents: 9300), Settlement(from: "sofia", to: "maya", amountCents: 7900),
                Settlement(from: "dev", to: "you", amountCents: 3300), Settlement(from: "sofia", to: "you", amountCents: 1400),
            ],
            bestDates: [DateOption(start: "2027-04-15", end: "2027-04-18", freeMembers: ["maya", "dev", "sofia", "mia"])]
        )
        return ("u-you", "Ana", [trip], ["demo": sums])
    }
}
#endif
