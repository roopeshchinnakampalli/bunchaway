import SwiftUI

extension Color {
    init(_ hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    static let lagoon = Color(0x006C89)
    static let ink = Color(0x0D2438)
    static let muted = Color(0x4C6376)
    static let mist = Color(0xF0F4F8)
    static let fill = Color(0xEDF2F6)
    static let notYet = Color(0xD9E2E9)
    static let danger = Color(0xA3182F)
    static let sunny = Color(0xF5B301)

    /// One color per friend. You are always yellow.
    static let friends: [Color] = [
        Color(0xF2745C), Color(0x2DB8A8), Color(0xB094E0), Color(0x6CB8EE), Color(0x9CCB5A),
        Color(0xF08FB8), Color(0xD9A066), Color(0x7F9CF5), Color(0x5CC9D6), Color(0xE58AE0),
    ]
}

enum Cover: String, CaseIterable, Identifiable {
    case beach, city, mountains, island, snow, camping, roadTrip = "road_trip", lake, desert, countryside

    var id: String { rawValue }
    var label: String { self == .roadTrip ? "Road trip" : rawValue.capitalized }
    var image: String { "cover_\(rawValue)" }
    var soft: String { "cover_\(rawValue)_soft" }
    static func of(_ key: String) -> Cover { Cover(rawValue: key) ?? .countryside }
}

/// A picture that fills whatever space it's given without changing the layout.
struct Picture: View {
    let name: String
    var alignment: Alignment = .center

    var body: some View {
        Color.clear
            .overlay(alignment: alignment) { Image(name).resizable().scaledToFill() }
            .clipped()
            .accessibilityHidden(true)
    }
}

/// Darkens the bottom of a picture so white words on it can be read.
struct Scrim: View {
    var from = 0.35
    var strength = 0.76

    var body: some View {
        LinearGradient(stops: [.init(color: .clear, location: from), .init(color: Color(0x061E30).opacity(strength), location: 1)], startPoint: .top, endPoint: .bottom)
            .allowsHitTesting(false)
    }
}

// MARK: People

/// How one person looks on one trip: their name, their letters and their color.
struct Friend: Identifiable, Hashable {
    let id: String
    let name: String
    let letters: String
    let color: Color
    let isMe: Bool

    static let former = Friend(id: "", name: "Former member", letters: "?", color: .notYet, isMe: false)
}

struct Friends {
    private let byId: [String: Friend]
    /// The people on the trip now
    let here: [Friend]

    init(_ trip: Trip, me userId: String?) {
        let all = trip.everyone.sorted { ($0.joinedAt, $0.id) < ($1.joinedAt, $1.id) }
        let names = all.map { $0.userId != nil && $0.userId == userId ? "You" : $0.name }
        let letters = initials(names)
        var next = 0
        var found: [String: Friend] = [:]
        for (i, member) in all.enumerated() {
            let isMe = member.userId != nil && member.userId == userId
            let color = isMe ? Color.sunny : Color.friends[next % Color.friends.count]
            if !isMe { next += 1 }
            found[member.id] = Friend(id: member.id, name: names[i], letters: letters[i], color: color, isMe: isMe)
        }
        byId = found
        here = trip.people.compactMap { found[$0.id] }
    }

    subscript(id: String?) -> Friend { byId[id ?? ""] ?? .former }
}

struct Avatar: View {
    let friend: Friend
    let size: CGFloat
    var ring = false

    var body: some View {
        Circle()
            .fill(friend.color.gradient)
            .overlay {
                Text(friend.letters)
                    .font(.system(size: size * (friend.letters.count > 2 ? 0.3 : 0.38), weight: .semibold))
                    .foregroundStyle(Color.ink)
            }
            .frame(width: size, height: size)
            .overlay { if ring { Circle().strokeBorder(.white, lineWidth: 2) } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(friend.name)
    }
}

struct Avatars: View {
    let friends: [Friend]
    let size: CGFloat
    var most = 6

    var body: some View {
        HStack(spacing: -size / 12) {
            ForEach(friends.prefix(most)) { Avatar(friend: $0, size: size, ring: true) }
            if friends.count > most {
                Avatar(friend: Friend(id: "more", name: "\(friends.count - most) more", letters: "+\(friends.count - most)", color: .notYet, isMe: false), size: size, ring: true)
            }
        }
    }
}

/// One segment per person, in their color when they're free.
struct Strap: View {
    let friends: [Friend]
    let on: (Friend) -> Bool
    var off = Color.notYet
    var gap: CGFloat = 2

    var body: some View {
        HStack(spacing: gap) {
            ForEach(friends) { RoundedRectangle(cornerRadius: 2.5).fill(on($0) ? $0.color : off) }
        }
        .accessibilityHidden(true)
    }
}

// MARK: Controls

/// The main button on a screen.
struct BigButton: View {
    let title: String
    var tint = Color.lagoon
    var text = Color.white
    var busy = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title).font(.headline).opacity(busy ? 0 : 1)
                if busy { ProgressView().tint(text) }
            }
            .frame(maxWidth: .infinity, minHeight: 40)
        }
        .foregroundStyle(text)
        .buttonStyle(.glassProminent)
        .tint(tint)
        .disabled(busy)
    }
}

struct SmallButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) { Text(title).font(.subheadline.weight(.semibold)).padding(.horizontal, 4).foregroundStyle(.white).frame(minHeight: 30) }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
    }
}

/// The floating bar above the tabs with the one thing to do next.
struct NextStep<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 12) { content }
            .padding(.leading, 20).padding(.trailing, 8).padding(.vertical, 8)
            .frame(minHeight: 58)
            .glassEffect(.regular.tint(.white.opacity(0.55)), in: .capsule)
            .padding(.horizontal, 16).padding(.bottom, 8)
    }
}

extension View {
    /// A white card
    func card(_ radius: CGFloat = 28) -> some View {
        background(.white, in: .rect(cornerRadius: radius)).shadow(color: Color.ink.opacity(0.07), radius: 14, y: 6)
    }
}
