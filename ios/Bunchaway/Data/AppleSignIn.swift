import AuthenticationServices
import CryptoKit
import Foundation
import Supabase

/// Sign in with Apple, exchanged for a Supabase session.
enum AppleSignIn {
    /// Apple gets the hash of the nonce. Supabase gets the original and checks that they match.
    static func makeNonce() -> String { UUID().uuidString + UUID().uuidString }

    static func hash(_ nonce: String) -> String {
        SHA256.hash(data: Data(nonce.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    static func finish(_ authorization: ASAuthorization, nonce: String) async throws {
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let data = credential.identityToken, let token = String(data: data, encoding: .utf8)
        else { throw FriendlyError("Apple didn't sign you in. Try again.") }

        // Apple shares the name only the very first time. Keep it until the server has it.
        if let name = credential.fullName?.formatted().trimmingCharacters(in: .whitespaces), !name.isEmpty {
            UserDefaults.standard.set(String(name.prefix(40)), forKey: pendingName)
        }
        try await API.client.auth.signInWithIdToken(credentials: .init(provider: .apple, idToken: token, nonce: nonce))
    }

    /// Sends the name Apple gave us, if the server doesn't have it yet.
    static func saveName(for userId: String) async {
        guard let name = UserDefaults.standard.string(forKey: pendingName) else { return }
        do {
            try await API.rename(userId, name)
            UserDefaults.standard.removeObject(forKey: pendingName)
        } catch {
            print("The name wasn't saved yet: \(error)")   // tried again on the next load
        }
    }

    private static let pendingName = "pendingAppleName"
}

/// A problem with wording that can be shown as it is.
struct FriendlyError: LocalizedError {
    let errorDescription: String?
    init(_ text: String) { errorDescription = text }
}
