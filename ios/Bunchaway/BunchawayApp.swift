import SwiftUI

@main
struct BunchawayApp: App {
    @State private var store = Store()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .tint(.lagoon)
                .preferredColorScheme(.light)
                .task { await store.start() }
                .onOpenURL { url in
                    // bunchaway://join/ABC234
                    guard url.scheme == "bunchaway", url.host() == "join" else { return }
                    store.pendingCode = InviteCode.clean(url.lastPathComponent)
                }
        }
    }
}

enum InviteCode {
    static func clean(_ text: String) -> String {
        String(text.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(6))
    }
}

enum Route: Hashable {
    case trip(String), people(String), settle(String)
}

struct RootView: View {
    @Environment(Store.self) private var store

    var body: some View {
        ZStack(alignment: .top) {
            switch store.access {
            case .loading: ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.mist)
            case .signedOut: WelcomeView()
            case .signedIn: TripsView()
            }
        }
        .overlay(alignment: .top) { NoticeView() }
    }
}

/// A short message that floats at the top and goes away by itself.
private struct NoticeView: View {
    @Environment(Store.self) private var store

    var body: some View {
        ZStack {
            if let notice = store.notice {
                Text(notice)
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                    .padding(.horizontal, 22).padding(.vertical, 13)
                    .glassEffect(.regular.tint(.white.opacity(0.7)))
                    .padding(.horizontal, 20)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task(id: notice) {
                        AccessibilityNotification.Announcement(notice).post()
                        try? await Task.sleep(for: .seconds(notice.count > 30 ? 4.5 : 2.6))
                        if !Task.isCancelled { store.notice = nil }
                    }
            }
        }
        .animation(.snappy, value: store.notice)
    }
}
