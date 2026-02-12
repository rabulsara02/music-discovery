//
//  AuthService.swift
//  Spotifly
//
//  Handles Spotify OAuth authentication using the Client Credentials flow.
//
//  ── How Client Credentials works ──────────────────────────────────────
//
//  The Client Credentials flow is the simplest OAuth 2.0 grant type. It is
//  designed for server-to-server (or app-to-API) communication where no
//  individual user login is required. The flow has three steps:
//
//  1. The app sends a POST request to https://accounts.spotify.com/api/token
//     with the client ID and client secret encoded as a Base64 Authorization
//     header, and a body of "grant_type=client_credentials".
//
//  2. Spotify validates the credentials and returns a JSON response containing
//     an access_token and an expires_in value (typically 3600 seconds / 1 hour).
//
//  3. The app attaches the access token as a Bearer token in the Authorization
//     header of every subsequent API request. When the token nears expiration,
//     the app repeats step 1 to obtain a fresh one.
//
//  This flow grants access to public Spotify data (search, browse, track
//  metadata, album art) but NOT to user-specific data (playlists, saved
//  tracks, playback control) — those require the Authorization Code flow.
//
//  ── Why a singleton? ──────────────────────────────────────────────────
//
//  A single shared instance ensures that every part of the app — the search
//  service, the detail screens, the preview player — shares one token and
//  one expiration clock. Without this, concurrent requests could each trigger
//  their own token fetch, wasting network calls and risking rate limits.
//

import Foundation

/// Manages Spotify API authentication via the OAuth 2.0 Client Credentials flow.
///
/// `AuthService` is a singleton (`AuthService.shared`) that owns the current
/// access token and its expiration timestamp. Other services call
/// `getValidToken()` before every API request — the method transparently
/// returns a cached token when it is still valid, or fetches a new one when
/// the current token is expired (or about to expire within 60 seconds).
///
/// ```swift
/// let token = try await AuthService.shared.getValidToken()
/// request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
/// ```
final class AuthService {

    // MARK: - Singleton

    /// The single, app-wide instance of `AuthService`.
    static let shared = AuthService()

    // MARK: - Token State

    /// The current OAuth access token, or `nil` if not yet authenticated.
    private var accessToken: String?

    /// The point in time after which `accessToken` should be considered expired.
    /// Calculated as `Date.now + expires_in - 60` to build in a 60-second safety
    /// buffer so we never attempt an API call with a token that is about to die.
    private var tokenExpiration: Date?

    // MARK: - Credentials

    /// Client ID pulled from the centralized `SpotifyAPI` constants.
    private let clientID = SpotifyAPI.clientID

    /// Client secret pulled from the centralized `SpotifyAPI` constants.
    private let clientSecret = SpotifyAPI.clientSecret

    // MARK: - Initializer

    /// Private initializer enforces the singleton pattern — no external code
    /// can create a second instance of `AuthService`.
    private init() {}

    // MARK: - Public API

    /// Returns a valid access token, fetching a new one if necessary.
    ///
    /// **Token reuse strategy:**
    /// - If a cached token exists *and* its expiration is more than 60 seconds
    ///   in the future, the cached token is returned immediately (no network call).
    /// - Otherwise, `authenticate()` is called to obtain a fresh token from
    ///   Spotify, which is then cached for subsequent calls.
    ///
    /// This method is `async throws` because the underlying token fetch is a
    /// network call that can fail for any reason described in `SpotifyError`.
    ///
    /// - Returns: A valid Bearer token string ready for the Authorization header.
    /// - Throws: `SpotifyError` if authentication fails.
    func getValidToken() async throws -> String {
        // Check whether the cached token is still usable.
        // The 60-second buffer prevents using a token that could expire mid-request.
        if let token = accessToken,
           let expiration = tokenExpiration,
           expiration > Date.now.addingTimeInterval(60) {
            print("🔑 Using cached Spotify token (expires \(expiration))")
            return token
        }

        // No valid token — request a fresh one.
        print("🔄 Fetching new Spotify access token...")
        try await authenticate()

        // After authenticate() succeeds, accessToken is guaranteed non-nil.
        guard let token = accessToken else {
            throw SpotifyError.authenticationFailed
        }

        return token
    }

    // MARK: - Private: Token Fetch

    /// Performs the Client Credentials token exchange with Spotify.
    ///
    /// **Step-by-step:**
    /// 1. Build the token endpoint URL from `SpotifyAPI.authURL`.
    /// 2. Create a POST request with two headers:
    ///    - `Authorization: Basic <base64(clientID:clientSecret)>`
    ///    - `Content-Type: application/x-www-form-urlencoded`
    /// 3. Set the request body to `grant_type=client_credentials`.
    /// 4. Fire the request via `URLSession` and verify an HTTP 200 response.
    /// 5. Decode the JSON into a `TokenResponse` to extract the token and TTL.
    /// 6. Cache the token and calculate its expiration (with a 60-second buffer).
    ///
    /// - Throws: `SpotifyError.invalidURL` if the auth URL is malformed.
    /// - Throws: `SpotifyError.networkError` if the request fails at the transport level.
    /// - Throws: `SpotifyError.authenticationFailed` if Spotify returns a non-200 status.
    /// - Throws: `SpotifyError.decodingError` if the response JSON cannot be parsed.
    private func authenticate() async throws {

        // 1. Build the URL.
        guard let url = URL(string: SpotifyAPI.authURL) else {
            throw SpotifyError.invalidURL
        }

        // 2. Create the request.
        var request = URLRequest(url: url)
        request.httpMethod = "POST"

        // Encode "clientID:clientSecret" as Base64 for the Basic auth header.
        let credentialString = "\(clientID):\(clientSecret)"
        guard let credentialData = credentialString.data(using: .utf8) else {
            throw SpotifyError.authenticationFailed
        }
        let base64Credentials = credentialData.base64EncodedString()

        request.setValue("Basic \(base64Credentials)", forHTTPHeaderField: "Authorization")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        // 3. Set the body.
        request.httpBody = "grant_type=client_credentials".data(using: .utf8)

        // 4. Execute the request.
        let data: Data
        let response: URLResponse

        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch let urlError as URLError {
            throw SpotifyError.from(urlError: urlError)
        } catch {
            throw SpotifyError.networkError(error)
        }

        // 5. Validate the HTTP status code.
        guard let httpResponse = response as? HTTPURLResponse else {
            throw SpotifyError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            print("❌ Authentication failed with status \(httpResponse.statusCode)")
            throw SpotifyError.authenticationFailed
        }

        // 6. Decode the token response.
        let tokenResponse: TokenResponse

        do {
            tokenResponse = try JSONDecoder().decode(TokenResponse.self, from: data)
        } catch {
            throw SpotifyError.decodingError(error)
        }

        // 7. Cache the token and calculate expiration.
        accessToken = tokenResponse.accessToken
        tokenExpiration = Date.now.addingTimeInterval(Double(tokenResponse.expiresIn) - 60)

        print("✅ Authenticated with Spotify (token expires in \(tokenResponse.expiresIn)s)")
        print("   Token expiration set to: \(tokenExpiration!)")
    }
}

// MARK: - Token Response Model

extension AuthService {

    /// The JSON payload Spotify returns from the token endpoint.
    ///
    /// Example response:
    /// ```json
    /// {
    ///   "access_token": "BQDj7...",
    ///   "token_type": "Bearer",
    ///   "expires_in": 3600
    /// }
    /// ```
    private struct TokenResponse: Codable {

        /// The Bearer token to attach to API requests.
        let accessToken: String

        /// Token type — always `"Bearer"` for Client Credentials.
        let tokenType: String

        /// Number of seconds until the token expires (typically 3600).
        let expiresIn: Int

        /// Maps Swift camelCase to the API's snake_case keys.
        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case tokenType   = "token_type"
            case expiresIn   = "expires_in"
        }
    }
}
