import Combine
import Foundation
import GoogleSignIn
import GoogleSignInSwift
import SwiftUI
import UIKit

@MainActor
final class GoogleAccount: ObservableObject {
    @Published private(set) var user: GIDGoogleUser?
    @Published private(set) var pendingRegistration: GIDGoogleUser?
    @Published private(set) var isRestoring = true
    @Published private(set) var isSigningIn = false
    @Published var invitationCode = ""
    @Published var errorMessage: String?

    private let registeredUserKey = "ipod.registeredGoogleUserID.v1"
    private let invitationCodeValue = "9187"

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

    func completeRegistration() {
        guard invitationCode == invitationCodeValue else {
            errorMessage = "Invitasjonskoden stemmer ikke."
            return
        }
        guard let pendingRegistration, let userID = pendingRegistration.userID else {
            errorMessage = "Logg inn med Google først."
            return
        }

        UserDefaults.standard.set(userID, forKey: registeredUserKey)
        user = pendingRegistration
        self.pendingRegistration = nil
        invitationCode = ""
        errorMessage = nil
    }

    func cancelRegistration() {
        pendingRegistration = nil
        invitationCode = ""
        errorMessage = nil
        GIDSignIn.sharedInstance.signOut()
    }

    func signOut() {
        user = nil
        pendingRegistration = nil
        errorMessage = nil
        GIDSignIn.sharedInstance.signOut()
    }

    func deleteAccount() {
        UserDefaults.standard.removeObject(forKey: registeredUserKey)
        user = nil
        pendingRegistration = nil
        invitationCode = ""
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
        guard let userID = googleUser.userID else {
            errorMessage = "Google-kontoen mangler en bruker-ID."
            return
        }
        if UserDefaults.standard.string(forKey: registeredUserKey) == userID {
            user = googleUser
            pendingRegistration = nil
            errorMessage = nil
        } else {
            pendingRegistration = googleUser
            errorMessage = nil
        }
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
            } else if account.pendingRegistration != nil {
                registrationForm
            } else {
                Text("Logg inn eller opprett konto med Google")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                GoogleSignInButton {
                    account.signIn()
                }
                .frame(width: 250, height: 48)
                .disabled(account.isSigningIn)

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

    private var registrationForm: some View {
        VStack(spacing: 12) {
            Text("Opprett iPod-konto")
                .font(.system(size: 16, weight: .semibold))
            Text("Skriv invitasjonskoden for å fullføre.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            TextField("Invitasjonskode", text: $account.invitationCode)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .multilineTextAlignment(.center)
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .padding(12)
                .background(.white, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(PlayerPalette.ink.opacity(0.12)))
            Button("Opprett konto") { account.completeRegistration() }
                .font(.system(size: 14, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(PlayerPalette.blue, in: RoundedRectangle(cornerRadius: 10))
                .foregroundStyle(.white)
            Button("Avbryt", role: .cancel) { account.cancelRegistration() }
                .font(.system(size: 12))
        }
        .frame(maxWidth: 270)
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
