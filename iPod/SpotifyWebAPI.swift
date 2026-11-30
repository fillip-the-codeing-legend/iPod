import AuthenticationServices
import Combine
import CryptoKit
import Foundation
import Security
import UIKit

struct SpotifyPlaylist: Decodable, Identifiable, Equatable {
    let id: String
    let name: String
    let uri: String
    let spotifyURL: URL?
    let artworkURL: URL?
    private let currentItems: SpotifyPlaylistCount?
    private let legacyTracks: SpotifyPlaylistCount?

    var trackCount: Int { currentItems?.total ?? legacyTracks?.total ?? 0 }

    private enum CodingKeys: String, CodingKey {
        case id, name, uri, externalURLs = "external_urls", images
        case currentItems = "items", legacyTracks = "tracks"
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        name = try values.decode(String.self, forKey: .name)
        uri = try values.decodeIfPresent(String.self, forKey: .uri) ?? "spotify:playlist:\(id)"
        spotifyURL = try values.decodeIfPresent(SpotifyExternalURLs.self, forKey: .externalURLs)?.spotify.flatMap(URL.init(string:))
        artworkURL = try values.decodeIfPresent([SpotifyImage].self, forKey: .images)?.first?.url
        currentItems = try values.decodeIfPresent(SpotifyPlaylistCount.self, forKey: .currentItems)
        legacyTracks = try values.decodeIfPresent(SpotifyPlaylistCount.self, forKey: .legacyTracks)
    }
}

struct SpotifyPlaylistEntry: Decodable, Identifiable {
    private let entryID = UUID()
    let item: SpotifyPlayableItem?
    let isLocal: Bool?

    var id: UUID { entryID }
    var canPlay: Bool {
        guard let item else { return false }
        return isLocal != true && item.type == "track" && item.uri != nil
    }

    private enum CodingKeys: String, CodingKey { case item, isLocal = "is_local" }
}

struct SpotifyPlayableItem: Decodable, Identifiable {
    let id: String?
    let uri: String?
    let name: String?
    let type: String?
    let artists: [SpotifyArtist]?
    let album: SpotifyAlbum?
    let spotifyURL: URL?

    var artistLine: String { artists?.compactMap(\.name).joined(separator: ", ") ?? "" }
    var artworkURL: URL? { album?.images?.first?.url }

    private enum CodingKeys: String, CodingKey {
        case id, uri, name, type, artists, album
        case externalURLs = "external_urls"
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeIfPresent(String.self, forKey: .id)
        uri = try values.decodeIfPresent(String.self, forKey: .uri)
        name = try values.decodeIfPresent(String.self, forKey: .name)
        type = try values.decodeIfPresent(String.self, forKey: .type)
        artists = try values.decodeIfPresent([SpotifyArtist].self, forKey: .artists)
        album = try values.decodeIfPresent(SpotifyAlbum.self, forKey: .album)
        spotifyURL = try values.decodeIfPresent(SpotifyExternalURLs.self, forKey: .externalURLs)?.spotify.flatMap(URL.init(string:))
    }
}

private struct SpotifyPlaylistCount: Decodable, Equatable { let total: Int? }
private struct SpotifyExternalURLs: Decodable { let spotify: String? }
private struct SpotifyImage: Decodable { let url: URL? }
private struct SpotifyArtist: Decodable { let name: String? }
private struct SpotifyAlbum: Decodable { let images: [SpotifyImage]? }
private struct SpotifyPlaylistPage: Decodable { let items: [SpotifyPlaylist]; let next: URL? }
private struct SpotifyPlaylistItemsPage: Decodable { let items: [SpotifyPlaylistEntry]; let next: URL? }

@MainActor
final class SpotifyWebAPIController: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    enum APIError: LocalizedError {
        case missingClientID
        case signInRequired
        case invalidCallback
        case authorizationDenied
        case missingPermission
        case accessRestricted
        case itemUnavailable
        case developmentQuotaExceeded
        case rateLimited(String?)
        case requestTimedOut
        case networkUnavailable
        case server(Int, String)
        case invalidResponse

        var code: Int {
            switch self {
            case .missingClientID, .networkUnavailable: 503
            case .signInRequired: 401
            case .invalidCallback: 400
            case .authorizationDenied, .missingPermission, .accessRestricted: 403
            case .itemUnavailable: 404
            case .developmentQuotaExceeded, .rateLimited: 429
            case .requestTimedOut: 408
            case .server(let statusCode, _): statusCode
            case .invalidResponse: 502
            }
        }

        var errorDescription: String? {
            let message: String
            switch self {
            case .missingClientID:
                message = "Legg inn Spotify-klient-ID i Info.plist før du kobler til."
            case .signInRequired:
                message = "Spotify-innloggingen er utløpt. Koble til Spotify på nytt."
            case .invalidCallback:
                message = "Spotify kunne ikke fullføre innloggingen. Prøv å koble til på nytt."
            case .authorizationDenied:
                message = "Du avbrøt Spotify-innloggingen eller ga ikke tilgang."
            case .missingPermission:
                message = "Spotify-tilgangen mangler lesetillatelse for private eller samarbeids-spillelister. Koble fra og logg inn på nytt."
            case .accessRestricted:
                message = "Spotify ga ikke tilgang. Kontroller at kontoen står på appens Development Mode-tillatelsesliste, at spillelisten er din eller du samarbeider om den, og at du har gitt spillelistetilgang."
            case .itemUnavailable:
                message = "Denne spillelisten eller sangen er ikke tilgjengelig på Spotify-kontoen din."
            case .developmentQuotaExceeded:
                message = "Spotify-kvoten for utviklerappen er brukt opp. Vent og prøv igjen senere."
            case .rateLimited(let retryAfter):
                if let retryAfter { message = "Spotify har satt en midlertidig grense. Prøv igjen om \(retryAfter) sekunder." }
                else { message = "Spotify har satt en midlertidig grense. Vent litt før du prøver igjen." }
            case .requestTimedOut:
                message = "Spotify svarte ikke i tide. Kontroller nettforbindelsen og prøv igjen."
            case .networkUnavailable:
                message = "Fikk ikke kontakt med Spotify. Kontroller nettforbindelsen og prøv igjen."
            case .server(_, let detail): message = detail
            case .invalidResponse: message = "Spotify sendte et svar i et format iPod ikke kunne lese."
            }
            return "\(code): \(message)"
        }
    }

    @Published private(set) var playlists: [SpotifyPlaylist] = []
    @Published private(set) var isAuthorized = false
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    private let redirectURL = URL(string: "no.ipod.music://spotify-callback")!
    private var accessToken: String?
    private var accessTokenExpiry = Date.distantPast
    private var authenticationSession: ASWebAuthenticationSession?

    static func errorMessage(_ error: Error) -> String {
        if let apiError = error as? APIError { return apiError.localizedDescription }
        return "500: \(error.localizedDescription)"
    }

    private var clientID: String {
        Bundle.main.object(forInfoDictionaryKey: "SpotifyClientID") as? String ?? ""
    }

    override init() {
        super.init()
        isAuthorized = SpotifyRefreshTokenStore.load() != nil
    }

    func connectAndLoadPlaylists() async {
        guard !clientID.isEmpty, clientID != "SET_SPOTIFY_CLIENT_ID" else {
            errorMessage = APIError.missingClientID.localizedDescription
            return
        }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            try await authorize()
            try await refreshPlaylists()
        } catch {
            errorMessage = Self.errorMessage(error)
        }
    }

    func refreshPlaylists() async throws {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let firstPage: SpotifyPlaylistPage = try await authorizedGET(URL(string: "https://api.spotify.com/v1/me/playlists?limit=50")!)
            var results = firstPage.items
            var next = firstPage.next
            var visited = Set<String>()

            while let pageURL = next {
                try Self.validateAPIURL(pageURL)
                guard visited.insert(pageURL.absoluteString).inserted else { break }
                let page: SpotifyPlaylistPage = try await authorizedGET(pageURL)
                results.append(contentsOf: page.items)
                next = page.next
            }
            playlists = results
            isAuthorized = true
        } catch {
            errorMessage = Self.errorMessage(error)
            throw error
        }
    }

    func playlist(with id: String) async throws -> SpotifyPlaylist {
        isLoading = true
        defer { isLoading = false }
        if let existing = playlists.first(where: { $0.id == id }) { return existing }
        let url = URL(string: "https://api.spotify.com/v1/playlists/\(id)")!
        return try await authorizedGET(url)
    }

    func playlistItems(for playlistID: String) async throws -> [SpotifyPlaylistEntry] {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        let encodedID = playlistID
        var components = URLComponents(string: "https://api.spotify.com/v1/playlists/\(encodedID)/items")!
        components.queryItems = [URLQueryItem(name: "limit", value: "50")]
        guard let firstURL = components.url else { throw APIError.invalidResponse }
        let firstPage: SpotifyPlaylistItemsPage = try await authorizedGET(firstURL)
        var entries = firstPage.items
        var next = firstPage.next
        var visited = Set<String>()

        while let pageURL = next {
            try Self.validateAPIURL(pageURL)
            guard visited.insert(pageURL.absoluteString).inserted else { break }
            let page: SpotifyPlaylistItemsPage = try await authorizedGET(pageURL)
            entries.append(contentsOf: page.items)
            next = page.next
        }
        return entries
    }

    func track(with id: String) async throws -> SpotifyPlayableItem {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        return try await authorizedGET(URL(string: "https://api.spotify.com/v1/tracks/\(id)")!)
    }

    func disconnect() {
        SpotifyRefreshTokenStore.delete()
        accessToken = nil
        accessTokenExpiry = .distantPast
        playlists = []
        isAuthorized = false
        errorMessage = nil
    }

    private func authorize() async throws {
        if SpotifyRefreshTokenStore.load() != nil {
            do {
                _ = try await validAccessToken()
                return
            } catch APIError.signInRequired {
                // The saved refresh token has expired or been revoked; ask the user to sign in again.
            }
        }

        let verifier = Self.randomURLSafeString(byteCount: 32)
        let challenge = Self.base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
        let state = Self.randomURLSafeString(byteCount: 32)
        var components = URLComponents(string: "https://accounts.spotify.com/authorize")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: redirectURL.absoluteString),
            URLQueryItem(name: "scope", value: "playlist-read-private playlist-read-collaborative"),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "state", value: state)
        ]
        guard let authURL = components.url else { throw APIError.invalidResponse }

        let callback = try await authorizationCallback(for: authURL)
        guard callback.state == state else { throw APIError.invalidCallback }
        guard let code = callback.code else { throw APIError.authorizationDenied }

        let tokens = try await exchangeCode(code, verifier: verifier)
        let grantedScopes = Set(tokens.scope?.split(separator: " ").map(String.init) ?? [])
        guard grantedScopes.isSuperset(of: ["playlist-read-private", "playlist-read-collaborative"]) else {
            throw APIError.missingPermission
        }
        accessToken = tokens.accessToken
        accessTokenExpiry = Date().addingTimeInterval(TimeInterval(tokens.expiresIn - 60))
        if let refreshToken = tokens.refreshToken { SpotifyRefreshTokenStore.save(refreshToken) }
        isAuthorized = true
    }

    private func authorizationCallback(for url: URL) async throws -> (code: String?, state: String?) {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: redirectURL.scheme) { [weak self] callbackURL, error in
                Task { @MainActor in
                    self?.authenticationSession = nil
                    if let error {
                        continuation.resume(throwing: APIError.authorizationDenied)
                        return
                    }
                    guard let callbackURL,
                          callbackURL.scheme == self?.redirectURL.scheme,
                          callbackURL.host == self?.redirectURL.host,
                          let values = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?.queryItems else {
                        continuation.resume(throwing: APIError.invalidCallback)
                        return
                    }
                    let response = Dictionary(values.compactMap { item in item.value.map { (item.name, $0) } }, uniquingKeysWith: { first, _ in first })
                    if response["error"] != nil {
                        continuation.resume(throwing: APIError.authorizationDenied)
                    } else {
                        continuation.resume(returning: (response["code"], response["state"]))
                    }
                }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            authenticationSession = session
            if !session.start() {
                authenticationSession = nil
                continuation.resume(throwing: APIError.invalidCallback)
            }
        }
    }

    private func exchangeCode(_ code: String, verifier: String) async throws -> SpotifyTokenResponse {
        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.formEncoded([
            "client_id": clientID,
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": redirectURL.absoluteString,
            "code_verifier": verifier
        ])
        let (data, response) = try await fetch(request)
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            throw Self.tokenError(statusCode: http.statusCode, data: data)
        }
        return try decodeTokenResponse(data)
    }

    private func validAccessToken() async throws -> String {
        if let accessToken, accessTokenExpiry > Date() { return accessToken }
        guard let refreshToken = SpotifyRefreshTokenStore.load() else { throw APIError.signInRequired }

        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.formEncoded([
            "client_id": clientID,
            "grant_type": "refresh_token",
            "refresh_token": refreshToken
        ])
        let (data, response) = try await fetch(request)
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            let tokenError = Self.tokenError(statusCode: http.statusCode, data: data)
            if http.statusCode == 400 || http.statusCode == 401 {
                SpotifyRefreshTokenStore.delete()
                isAuthorized = false
                accessToken = nil
            }
            throw tokenError
        }

        let tokens = try decodeTokenResponse(data)
        accessToken = tokens.accessToken
        accessTokenExpiry = Date().addingTimeInterval(TimeInterval(tokens.expiresIn - 60))
        if let rotatedRefreshToken = tokens.refreshToken { SpotifyRefreshTokenStore.save(rotatedRefreshToken) }
        return tokens.accessToken
    }

    private func authorizedGET<Response: Decodable>(_ url: URL, mayRefresh: Bool = true) async throws -> Response {
        try Self.validateAPIURL(url)
        let token = try await validAccessToken()
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await fetch(request)
        guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }

        if http.statusCode == 401, mayRefresh {
            accessToken = nil
            accessTokenExpiry = .distantPast
            _ = try await validAccessToken()
            return try await authorizedGET(url, mayRefresh: false)
        }
        if http.statusCode == 401 {
            SpotifyRefreshTokenStore.delete()
            accessToken = nil
            accessTokenExpiry = .distantPast
            isAuthorized = false
            throw APIError.signInRequired
        }
        guard (200..<300).contains(http.statusCode) else {
            switch http.statusCode {
            case 401: throw APIError.signInRequired
            case 403: throw APIError.accessRestricted
            case 404: throw APIError.itemUnavailable
            case 429:
                if Self.isDevelopmentQuotaExceeded(data) {
                    throw APIError.developmentQuotaExceeded
                }
                throw APIError.rateLimited(http.value(forHTTPHeaderField: "Retry-After"))
            default: throw APIError.server(http.statusCode, "Spotify svarte med feil \(http.statusCode). Prøv igjen senere.")
            }
        }
        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw APIError.invalidResponse
        }
    }

    private static func validateAPIURL(_ url: URL) throws {
        guard url.scheme == "https", url.host == "api.spotify.com", url.path.hasPrefix("/v1/") else {
            throw APIError.invalidResponse
        }
    }

    private func fetch(_ request: URLRequest) async throws -> (Data, URLResponse) {
        do {
            return try await URLSession.shared.data(for: request)
        } catch let error as URLError where error.code == .timedOut {
            throw APIError.requestTimedOut
        } catch {
            throw APIError.networkUnavailable
        }
    }

    private func decodeTokenResponse(_ data: Data) throws -> SpotifyTokenResponse {
        do {
            return try JSONDecoder().decode(SpotifyTokenResponse.self, from: data)
        } catch {
            throw APIError.invalidResponse
        }
    }

    private static func tokenError(statusCode: Int, data: Data) -> Error {
        if statusCode == 403 { return APIError.accessRestricted }
        let oauthError = try? JSONDecoder().decode(SpotifyOAuthError.self, from: data)
        if oauthError?.error == "invalid_grant" { return APIError.signInRequired }
        if oauthError?.error == "invalid_client" {
            return APIError.server(statusCode, "Spotify avviste klient-ID-en. Kontroller SpotifyClientID og Developer Dashboard-oppsettet.")
        }
        if let description = oauthError?.description {
            return APIError.server(statusCode, "Spotify-innloggingen feilet: \(description)")
        }
        if statusCode == 400 || statusCode == 401 { return APIError.signInRequired }
        return APIError.server(statusCode, "Spotify-innloggingen feilet (\(statusCode)). Prøv igjen.")
    }

    private static func isDevelopmentQuotaExceeded(_ data: Data) -> Bool {
        guard let response = try? JSONDecoder().decode(SpotifyAPIErrorEnvelope.self, from: data) else {
            return false
        }
        return response.error.reason == "QUOTA_EXCEEDED"
    }

    private static func formEncoded(_ values: [String: String]) -> Data {
        var components = URLComponents()
        components.queryItems = values.map { URLQueryItem(name: $0.key, value: $0.value) }
        return Data((components.percentEncodedQuery ?? "").utf8)
    }

    private static func randomURLSafeString(byteCount: Int) -> String {
        var bytes = [UInt8](repeating: 0, count: byteCount)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        precondition(status == errSecSuccess, "Unable to generate secure Spotify PKCE value")
        return base64URL(Data(bytes))
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow) ?? UIWindow()
    }
}

private struct SpotifyTokenResponse: Decodable {
    let accessToken: String
    let tokenType: String
    let expiresIn: Int
    let refreshToken: String?
    let scope: String?

    private enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case tokenType = "token_type"
        case expiresIn = "expires_in"
        case refreshToken = "refresh_token"
        case scope
    }
}

private struct SpotifyOAuthError: Decodable {
    let error: String?
    let description: String?

    private enum CodingKeys: String, CodingKey {
        case error
        case description = "error_description"
    }
}

private struct SpotifyAPIErrorEnvelope: Decodable {
    let error: SpotifyAPIErrorBody
}

private struct SpotifyAPIErrorBody: Decodable {
    let reason: String?
}

private enum SpotifyRefreshTokenStore {
    private static let service = Bundle.main.bundleIdentifier ?? "no.ipod.music"
    private static let account = "spotify-web-api-refresh-token"

    static func load() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ token: String) {
        let data = Data(token.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var insert = query
            insert[kSecValueData as String] = data
            insert[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            SecItemAdd(insert as CFDictionary, nil)
        }
    }

    static func delete() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
