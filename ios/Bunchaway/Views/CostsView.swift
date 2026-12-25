import SwiftUI

/// The trip's cover fading into the page, behind the costs
private struct SoftTop: View {
    let trip: Trip

    var body: some View {
        VStack(spacing: 0) {
            Picture(name: Cover.of(trip.cover).soft).frame(height: 340)
                .overlay { LinearGradient(colors: [Color.mist.opacity(0.4), Color.mist.opacity(0.7), .mist], startPoint: .top, endPoint: .bottom) }
            Color.mist
        }
        .ignoresSafeArea()
    }
}

struct CostsView: View {
    @Environment(Store.self) private var store
    let trip: Trip
    let sums: TripSums
    let friends: Friends
    let me: Member
    let add: () -> Void
    let settle: () -> Void
    @State private var opened: Cost?

    var body: some View {
        let mine = sums.balances.first { $0.memberId == me.id }?.cents ?? 0
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 0) {
                    Text(trip.balanceWords(mine)).font(.body.weight(.medium))
                    Text(money(abs(mine), trip.currency)).font(.system(size: 60, weight: .bold)).tracking(-2).lineLimit(1).minimumScaleFactor(0.5)
                }
                .foregroundStyle(Color.ink)
                if trip.costs.isEmpty {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Add the first thing someone paid for. Everyone's share is worked out for you.").foregroundStyle(Color.muted)
                        BigButton(title: "Add a cost", action: add)
                    }
                    .padding(22).card()
                } else {
                    balances
                    list
                }
            }
            .padding(.horizontal, 16).padding(.bottom, 24)
        }
        .background { SoftTop(trip: trip) }
        .safeAreaInset(edge: .bottom) {
            if !trip.costs.isEmpty || !trip.payments.isEmpty {
                let count = sums.settlements.count
                NextStep {
                    Text(count == 0 ? "Everyone is square" : "\(plural(count, "payment")) \(count == 1 ? "settles" : "settle") it all")
                        .font(.headline).foregroundStyle(Color.ink).frame(maxWidth: .infinity, alignment: .leading)
                    SmallButton(title: "Settle up", action: settle)
                }
            }
        }
        .sheet(item: $opened) { CostSheet(trip: trip, cost: $0, friends: friends, me: me) }
    }

    private var balances: some View {
        let most = CGFloat(max(1, sums.balances.map { abs($0.cents) }.max() ?? 1))
        return VStack(spacing: 14) {
            HStack { Text("Owes"); Spacer(); Text("Gets back") }.font(.footnote).foregroundStyle(Color.muted).padding(.leading, 48)
            ForEach(sums.balances, id: \.memberId) { balance in
                let friend = friends[balance.memberId]
                HStack(spacing: 12) {
                    Avatar(friend: friend, size: 36).accessibilityHidden(true)
                    VStack(spacing: 5) {
                        HStack {
                            Text(friend.name).lineLimit(1)
                            Spacer()
                            Text((balance.cents > 0 ? "+" : "") + money(balance.cents, trip.currency)).monospacedDigit().foregroundStyle(balance.cents == 0 ? Color.muted : .ink)
                        }
                        .font(.callout.weight(.semibold))
                        GeometryReader { area in
                            let half = area.size.width / 2
                            let bar = half * CGFloat(abs(balance.cents)) / most
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.fill)
                                UnevenRoundedRectangle(
                                    topLeadingRadius: balance.cents < 0 ? 5 : 0, bottomLeadingRadius: balance.cents < 0 ? 5 : 0,
                                    bottomTrailingRadius: balance.cents < 0 ? 0 : 5, topTrailingRadius: balance.cents < 0 ? 0 : 5
                                )
                                .fill(friend.color).frame(width: bar).offset(x: balance.cents < 0 ? half - bar : half)
                                Rectangle().fill(Color(0xA9B9C5)).frame(width: 1).offset(x: half)
                            }
                        }
                        .frame(height: 10).accessibilityHidden(true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .foregroundStyle(Color.ink).padding(18).card()
    }

    private var list: some View {
        VStack(spacing: 0) {
            ForEach(trip.costs.sorted { $0.createdAt > $1.createdAt }) { cost in
                let payer = friends[cost.paidBy]
                let share = cost.shares.first { $0.memberId == me.id }?.cents
                Button { opened = cost } label: {
                    HStack(spacing: 14) {
                        Avatar(friend: payer, size: 42)
                        VStack(alignment: .leading) {
                            Text(cost.what).font(.headline).lineLimit(2)
                            Text("\(payer.name) paid").font(.subheadline).foregroundStyle(Color.muted)
                        }
                        Spacer(minLength: 0)
                        VStack(alignment: .trailing) {
                            Text(money(cost.amountCents, trip.currency)).font(.headline)
                            Text(share.map { "Yours \(money($0, trip.currency))" } ?? "Not yours").font(.subheadline).foregroundStyle(Color.muted)
                        }
                        .monospacedDigit()
                    }
                    .foregroundStyle(Color.ink).multilineTextAlignment(.leading).frame(minHeight: 72).contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 6).card()
    }
}

private struct CostSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let trip: Trip
    let cost: Cost
    let friends: Friends
    let me: Member

    var body: some View {
        NavigationStack {
            List {
                Section { LabeledContent("\(friends[cost.paidBy].name) paid", value: money(cost.amountCents, trip.currency)) }
                Section("Split between") {
                    ForEach(cost.shares, id: \.memberId) { LabeledContent(friends[$0.memberId].name, value: money($0.cents, trip.currency)) }
                }
                if me.role == "organizer" || me.id == cost.addedBy || me.id == cost.paidBy {
                    Button("Delete cost", role: .destructive) { store.deleteCost(trip, cost); dismiss() }
                }
            }
            .navigationTitle(cost.what).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

struct AddCostView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let trip: Trip
    let friends: Friends
    let me: Member
    @State private var amount = ""
    @State private var what = ""
    @State private var payer: String?
    @State private var leftOut: Set<String> = []
    @State private var problem: String?

    var body: some View {
        let split = friends.here.filter { !leftOut.contains($0.id) }
        let cents = parseCents(amount)
        let shares = Dictionary(uniqueKeysWithValues: zip(split.map(\.id), evenShares(cents ?? 0, split.count)))
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 0) {
                        Text("Amount in \(trip.currency)").font(.subheadline.weight(.semibold))
                        TextField("", text: $amount, prompt: Text("0.00").foregroundStyle(Color.muted.opacity(0.6)))
                            .font(.system(size: 66, weight: .bold)).multilineTextAlignment(.center).keyboardType(.decimalPad)
                            .accessibilityLabel("Amount")
                            .onChange(of: amount) { old, new in
                                if new.wholeMatch(of: /\d{0,6}([.,]\d{0,2})?/) == nil { amount = old }
                                problem = nil
                            }
                    }
                    VStack(alignment: .leading, spacing: 20) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("What was it for?").font(.headline)
                            TextField("Groceries", text: $what).submitLabel(.done)
                                .padding(.horizontal, 18).frame(height: 52).background(Color.fill, in: .rect(cornerRadius: 18))
                                .onChange(of: what) { what = String(what.prefix(60)); problem = nil }
                        }
                        Text("Who paid?").font(.headline)
                        picker(on: { $0.id == payer ?? me.id }, note: { _ in nil }) { payer = $0.id }
                        Text(split.isEmpty ? "Pick at least one person" : split.count == 1 ? "All of it is for 1 person" : "Split evenly between \(split.count) people").font(.headline)
                        picker(on: { !leftOut.contains($0.id) }, note: { friend in
                            leftOut.contains(friend.id) ? "Not in" : cents == nil ? "In" : money(shares[friend.id] ?? 0, trip.currency)
                        }) { friend in
                            if leftOut.remove(friend.id) == nil { leftOut.insert(friend.id) }
                            problem = nil
                        }
                        if let problem { Text(problem).font(.subheadline.weight(.semibold)).foregroundStyle(Color.danger).frame(maxWidth: .infinity) }
                        BigButton(title: "Add cost", busy: store.busy) { save(cents, split.map(\.id)) }
                    }
                    .padding(20).card(34)
                }
                .foregroundStyle(Color.ink).padding(12)
            }
            .scrollDismissesKeyboard(.interactively)
            .background { SoftTop(trip: trip) }
            .navigationTitle("Add a cost").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
        }
        .overlay(alignment: .top) { SheetNotice() }
    }

    private func save(_ cents: Int?, _ split: [String]) {
        let name = what.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let cents else { problem = "Enter an amount first."; return }
        guard !name.isEmpty else { problem = "Say what it was for."; return }
        guard !split.isEmpty else { problem = "Pick at least one person to split it."; return }
        store.addCost(trip, what: name, cents: cents, paidBy: payer ?? me.id, split: split) { dismiss() }
    }

    private func picker(on: @escaping (Friend) -> Bool, note: @escaping (Friend) -> String?, tap: @escaping (Friend) -> Void) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 62), spacing: 4)], spacing: 12) {
            ForEach(friends.here) { friend in
                let chosen = on(friend)
                Button { tap(friend) } label: {
                    VStack(spacing: 3) {
                        Avatar(friend: friend, size: 46).opacity(chosen ? 1 : 0.55).padding(5)
                            .overlay { if chosen { Circle().strokeBorder(Color.lagoon, lineWidth: 3) } }
                        Text(friend.name).font(.footnote.weight(chosen ? .semibold : .medium)).lineLimit(1)
                        if let note = note(friend) { Text(note).font(.caption).foregroundStyle(Color.muted).lineLimit(1).minimumScaleFactor(0.7) }
                    }
                    .frame(maxWidth: .infinity).contentShape(.rect)
                }
                .buttonStyle(.plain).accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
    }
}

struct SettleView: View {
    @Environment(Store.self) private var store
    let trip: Trip

    var body: some View {
        let friends = Friends(trip, me: store.userId)
        let sums = store.sums[trip.id] ?? TripSums()
        if let me = trip.me(store.userId) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Settle up").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                        Text("Pay each other however you like, then tick it off here. Bunchaway doesn't move any money.").foregroundStyle(Color(0x30475A))
                    }
                    .padding(.horizontal, 4)
                    ForEach(sums.settlements, id: \.self) { payment in row(payment, friends[payment.from], friends[payment.to], me) }
                    if sums.settlements.isEmpty {
                        ZStack(alignment: .bottomLeading) {
                            Picture(name: Cover.of(trip.cover).image)
                            Scrim()
                            VStack(alignment: .leading) {
                                Text("All settled up").font(.system(size: 32, weight: .bold))
                                Text("Nobody owes anybody anything.")
                            }
                            .foregroundStyle(.white).padding(24)
                        }
                        .frame(height: 320).clipShape(.rect(cornerRadius: 36))
                    }
                    if !trip.payments.isEmpty { paid(friends, me) }
                }
                .foregroundStyle(Color.ink).padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background { SoftTop(trip: trip) }
        }
    }

    private func row(_ payment: Settlement, _ from: Friend, _ to: Friend, _ me: Member) -> some View {
        HStack(spacing: 14) {
            HStack(spacing: 6) {
                Avatar(friend: from, size: 42)
                Image(systemName: "arrow.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.muted)
                Avatar(friend: to, size: 42)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading) {
                Text(money(payment.amountCents, trip.currency)).font(.title2.bold())
                Text(from.isMe ? "You pay \(to.name)" : "\(from.name) pays \(to.isMe ? "you" : to.name)").font(.subheadline).foregroundStyle(Color.muted)
            }
            Spacer(minLength: 0)
            Button("Mark \(from.name) to \(to.name) as paid", systemImage: "checkmark") { store.markPaid(trip, payment, me) }
                .labelStyle(.iconOnly).font(.headline).foregroundStyle(.white).frame(width: 46, height: 46).background(Color.lagoon, in: .circle)
        }
        .padding(.horizontal, 18).padding(.vertical, 16).card()
    }

    private func paid(_ friends: Friends, _ me: Member) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Paid").font(.title3.weight(.semibold))
            ForEach(trip.payments.sorted { $0.createdAt > $1.createdAt }) { payment in
                let to = friends[payment.to]
                HStack {
                    VStack(alignment: .leading) {
                        Text(money(payment.amountCents, trip.currency)).font(.headline)
                        Text("\(friends[payment.from].name) to \(to.isMe ? "you" : to.name)").font(.subheadline).foregroundStyle(Color.muted)
                    }
                    Spacer()
                    if me.role == "organizer" || [payment.from, payment.to, payment.recordedBy].contains(me.id) {
                        Button("Undo") { store.undoPayment(trip, payment) }.frame(minHeight: 44)
                    }
                }
                .frame(minHeight: 56)
            }
        }
        .padding(18).card()
    }
}
