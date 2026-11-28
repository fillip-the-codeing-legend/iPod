import Combine
import Foundation
import GoogleSignIn
import GoogleSignInSwift
import SwiftUI
import UIKit

@MainActor
final class GoogleAccount: ObservableObject {
    @Published private(set) var user: GIDGoogleUser?
    @Published private(set) var isGuestSession = false
    @Published private(set) var isRestoring = true
    @Published private(set) var isSigningIn = false
    @Published var errorMessage: String?


    private var clientID: String {
        Bundle.main.object(forInfoDictionaryKey: "GIDClientID") as? String ?? ""
    }

    private var isConfigured: Bool {
        !clientID.isEmpty && !clientID.contains("YOUR_GOOGLE") && !clientID.contains("SET_GOOGLE")
    }

    init() {
        guard configure() else {
            isRestoring = false
            return
        }

        GIDSignIn.sharedInstance.restorePreviousSignIn { [weak self] restoredUser, error in
            Task { @MainActor in
                guard let self else { return }
                if let restoredUser, error == nil {
                    self.accept(restoredUser)
                }
                self.isRestoring = false
            }
        }
    }

    func handle(_ url: URL) {
        GIDSignIn.sharedInstance.handle(url)
    }

    func signIn() {
        guard configure() else {
            errorMessage = "Legg inn Google OAuth-klient-ID i Info.plist først."
            return
        }
        guard let presenter = UIApplication.shared.activeRootViewController else {
            errorMessage = "Kunne ikke åpne Google-innlogging. Prøv igjen."
            return
        }

        errorMessage = nil
        isSigningIn = true
        GIDSignIn.sharedInstance.signIn(withPresenting: presenter) { [weak self] result, error in
            Task { @MainActor in
                guard let self else { return }
                self.isSigningIn = false
                if let error {
                    self.errorMessage = error.localizedDescription
                    return
                }
                guard let signedInUser = result?.user else {
                    self.errorMessage = "Google-innlogging ble ikke fullført."
                    return
                }
                self.accept(signedInUser)
            }
        }
    }

    func continueAsGuest() {
        user = nil
        isGuestSession = true
        errorMessage = nil
    }

    func signOut() {
        user = nil
        isGuestSession = false
        errorMessage = nil
        GIDSignIn.sharedInstance.signOut()
    }

    func deleteAccount() {
        user = nil
        isGuestSession = false
        errorMessage = nil
        GIDSignIn.sharedInstance.disconnect { _ in }
    }

    var displayName: String {
        user?.profile?.name ?? user?.profile?.email ?? "Google-bruker"
    }

    private func configure() -> Bool {
        guard isConfigured else { return false }
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        return true
    }

    private func accept(_ googleUser: GIDGoogleUser) {
        guard googleUser.userID != nil else {
            errorMessage = "Google-kontoen mangler en bruker-ID."
            return
        }
        user = googleUser
        isGuestSession = false
        errorMessage = nil
    }
}

struct GoogleSignInScreen: View {
    @ObservedObject var account: GoogleAccount

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "music.note.list")
                .font(.system(size: 38, weight: .light))
                .foregroundStyle(PlayerPalette.blue)
            Text("iPod")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(PlayerPalette.ink)

            if account.isRestoring {
                ProgressView("Sjekker innlogging …")
                    .tint(PlayerPalette.blue)
            } else {
                Text("Opprett konto eller logg inn med Google for full tilgang")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                GoogleSignInButton {
                    account.signIn()
                }
                .frame(width: 250, height: 48)
                .disabled(account.isSigningIn)

                Button("Fortsett som gjest") { account.continueAsGuest() }
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 250, minHeight: 44)
                    .background(.white, in: RoundedRectangle(cornerRadius: 10))
                    .foregroundStyle(PlayerPalette.ink)

                if account.isSigningIn {
                    ProgressView().tint(PlayerPalette.blue)
                }
            }

            if let errorMessage = account.errorMessage {
                Text(errorMessage)
                    .font(.system(size: 12))
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PlayerPalette.paper.ignoresSafeArea())
    }

}

private extension UIApplication {
    var activeRootViewController: UIViewController? {
        connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first(where: { $0.activationState == .foregroundActive })?
            .windows.first(where: \.isKeyWindow)?
            .rootViewController
    }
}
