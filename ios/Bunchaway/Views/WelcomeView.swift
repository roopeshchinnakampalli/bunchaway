import AuthenticationServices
import SwiftUI

struct WelcomeView: View {
    @Environment(Store.self) private var store
    @State private var nonce = AppleSignIn.makeNonce()
    @State private var askForCode = false
    @State private var code = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Spacer()
            Text("Get everyone on the same trip")
                .font(.system(size: 44, weight: .bold)).tracking(-1.2)
                .accessibilityAddTraits(.isHeader)
            Text("Agree on dates, pick a place and split the costs with your friends.")
                .font(.system(size: 18)).padding(.bottom, 14)
            SignInWithAppleButton(.continue) { request in
                nonce = AppleSignIn.makeNonce()
                request.requestedScopes = [.fullName]
                request.nonce = AppleSignIn.hash(nonce)
            } onCompletion: { result in
                switch result {
                case .success(let authorization): store.finishApple(authorization, nonce: nonce)
                case .failure(let error):
                    if (error as? ASAuthorizationError)?.code != .canceled { store.notice = "Apple didn't sign you in. Try again." }
                }
            }
            .signInWithAppleButtonStyle(.white)
            .frame(height: 54)
            .clipShape(.capsule)
            .disabled(store.busy)
            Button {
                code = store.pendingCode ?? ""
                askForCode = true
            } label: {
                Text(store.pendingCode.map { "Invite code \($0) saved" } ?? "I have an invite code")
                    .font(.headline).frame(maxWidth: .infinity, minHeight: 40)
            }
            .buttonStyle(.glass)
            #if DEBUG
            Button("Test sign-in (debug builds only)") { store.signInForTesting() }
                .font(.footnote).frame(maxWidth: .infinity, minHeight: 44)
            #endif
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20).padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .background {
            ZStack { Picture(name: Cover.mountains.image); Scrim(from: 0.4, strength: 0.8) }.ignoresSafeArea()
        }
        .alert("Your invite code", isPresented: $askForCode) {
            TextField("ABC234", text: $code).textInputAutocapitalization(.characters).autocorrectionDisabled()
            Button("Save") {
                let clean = InviteCode.clean(code)
                store.pendingCode = clean.count == 6 ? clean : nil
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Type the 6 characters your friend sent you. You'll see the trip as soon as you sign in.")
        }
    }
}
