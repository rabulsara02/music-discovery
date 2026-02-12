//
//  SpotifyService.swift
//  Spotifly
//
//  The primary API client for the Spotify Web API. Every screen that needs
//  Spotify data — search results, track details, album artwork — goes
//  through this service. It sits on top of AuthService (which supplies
//  valid OAuth tokens) and URLSession (which handles the actual HTTP calls),
//  so the rest of the app never constructs URLs or parses raw JSON directly.
//
//  ── Request lifecycle ─────────────────────────────────────────────────
//
//  1. Caller invokes a high-level method (e.g. searchTracks(query:limit:)).
//  2. SpotifyService asks AuthService for a valid Bearer token.
//  3. SpotifyService builds a URLRequest with the correct endpoint, query
//     parameters, and Authorization header.
//  4. URLSession fires the request; SpotifyService inspects the HTTP status.
//  5. On success, the JSON body is decoded into the matching Codable model
//     and returned. On failure, a typed SpotifyError is thrown.
//
//  ── Why .convertFromSnakeCase? ────────────────────────────────────────
//
//  The shared JSONDecoder is configured with .convertFromSnakeCase as a
//  project-wide safety net. Models that already define explicit CodingKeys
//  (like Track) will use those keys; models that don't will still decode
//  correctly because the decoder handles the snake_case → camelCase mapping
//  automatically. This means adding new Codable models requires zero
//  boilerplate unless a field name doesn't follow standard conventions.
//

import Foundation

/// Main API client for the Spotify Web API.
///
/// `SpotifyService` is the single entry point for all data-fetching operations.
/// It delegates authentication to `AuthService`, constructs requests against the
/// base URL defined in `SpotifyAPI.baseURL`, and decodes responses using a shared
/// `JSONDecoder` configured for Spotify's snake_case JSON convention.
///
/// **Usage:**
/// ```swift
/// // Search for tracks
/// let tracks = try await SpotifyService.shared.searchTracks(query: "Taylor Swift")
/// print("Found \(tracks.count) tracks")
///
/// // Fetch a single track by ID
/// let track = try await SpotifyService.shared.getTrack(id: "11dFghVXANMlKmJXsNCbNl")
/// print(track.name)
/// ```
final class SpotifyService {

    // MARK: - Singleton

    /// The single, app-wide instance of `SpotifyService`.
    static let shared = SpotifyService()

    // MARK: - Dependencies

    /// Root URL for all Spotify Web API v1 endpoints.
    private let baseURL = SpotifyAPI.baseURL

    /// Shared auth service that supplies valid OAuth Bearer tokens.
    private let authService = AuthService.shared

    /// Shared URL session used for every outbound request.
    private let session = URLSession.shared

    /// JSON decoder pre-configured with `.convertFromSnakeCase` so models
    /// that omit explicit `CodingKeys` still decode correctly from Spotify's
    /// snake_case JSON. Models with their own `CodingKeys` are unaffected.
    private let decoder: JSONDecoder

    // MARK: - Initializer

    /// Private initializer enforces the singleton pattern and configures
    /// the shared decoder with Spotify-compatible settings.
    private init() {
        decoder = JSONDecoder()
//        decoder.keyDecodingStrategy = .convertFromSnakeCase
    }

    // MARK: - Search

    /// Searches the Spotify catalog for tracks matching a query string.
    ///
    /// Hits the `GET /v1/search` endpoint with `type=track` and returns the
    /// array of `Track` objects from the first page of results.
    ///
    /// ```swift
    /// let tracks = try await SpotifyService.shared.searchTracks(query: "Bohemian Rhapsody")
    /// for track in tracks {
    ///     print("\(track.name) — \(track.artistName)")
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - query: Free-text search string (e.g. `"Taylor Swift"`, `"Bohemian Rhapsody"`).
    ///   - limit: Maximum number of tracks to return (1–50, default 20).
    /// - Returns: An array of `Track` objects matching the query.
    /// - Throws: `SpotifyError` if authentication, networking, or decoding fails.
    func searchTracks(query: String, limit: Int = 10) async throws -> [Track] {
        print("🔍 Searching for: \(query)")

        // 1. Obtain a valid Bearer token.
        let token = try await authService.getValidToken()

        // 2. Build the search URL with query parameters.
        guard var components = URLComponents(string: "\(baseURL)/search") else {
            throw SpotifyError.invalidURL
        }

        components.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "type", value: "track"),
            URLQueryItem(name: "limit", value: "5"),

//            URLQueryItem(name: "limit", value: "\(limit)"),
//            URLQueryItem(name: "market", value: "US")
        ]

        guard let url = components.url else {
            throw SpotifyError.invalidURL
        }

        // 3. Create an authorized GET request.
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        print("🌐 [GET] \(url)")

        // 4. Execute the request and validate the response.
        let data = try await execute(request: request)

        // 5. Decode the nested search response.
        let searchResponse: SearchResponse

        do {
            searchResponse = try decoder.decode(SearchResponse.self, from: data)
        } catch let error as DecodingError {
            print("❌ Decoding failed: \(error)")
            throw SpotifyError.decodingError(error)
        }

        let tracks = searchResponse.tracks.items

        print("✅ Found \(tracks.count) tracks")
        if let first = tracks.first {
            print("   First result: \(first.name) — \(first.artistName)")
        }

        return tracks
    }

    // MARK: - Get Track

    /// Fetches a single track by its Spotify ID.
    ///
    /// Hits the `GET /v1/tracks/{id}` endpoint and returns the decoded `Track`.
    ///
    /// ```swift
    /// let track = try await SpotifyService.shared.getTrack(id: "11dFghVXANMlKmJXsNCbNl")
    /// print("\(track.name) — \(track.formattedDuration)")
    /// ```
    ///
    /// - Parameter id: The Spotify track ID (e.g. `"11dFghVXANMlKmJXsNCbNl"`).
    /// - Returns: The fully populated `Track` object.
    /// - Throws: `SpotifyError` if authentication, networking, or decoding fails.
    func getTrack(id: String) async throws -> Track {
        print("🎵 Fetching track: \(id)")

        // 1. Obtain a valid Bearer token.
        let token = try await authService.getValidToken()

        // 2. Build the track endpoint URL.
        guard let url = URL(string: "\(baseURL)/tracks/\(id)") else {
            throw SpotifyError.invalidURL
        }

        // 3. Create an authorized GET request.
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        print("🌐 [GET] \(url)")

        // 4. Execute the request and validate the response.
        let data = try await execute(request: request)

        // 5. Decode the track.
        let track: Track

        do {
            track = try decoder.decode(Track.self, from: data)
        } catch let error as DecodingError {
            print("❌ Decoding failed: \(error)")
            throw SpotifyError.decodingError(error)
        }

        print("✅ Fetched track: \(track.name) — \(track.artistName)")

        return track
    }

    // MARK: - Private: Request Execution

    /// Fires a `URLRequest`, validates the HTTP status, and returns the raw
    /// response `Data` on success.
    ///
    /// This is the single choke-point for all outbound requests. Centralizing
    /// the status-code inspection here means each public method only needs to
    /// worry about decoding — not about transport errors or HTTP semantics.
    ///
    /// - Parameter request: A fully configured `URLRequest` (URL, method, headers).
    /// - Returns: The raw response body `Data`.
    /// - Throws: `SpotifyError.networkError` for transport failures,
    ///   `SpotifyError.authenticationFailed` for 401,
    ///   `SpotifyError.rateLimited` for 429,
    ///   `SpotifyError.apiError` for any other non-2xx status.
    private func execute(request: URLRequest) async throws -> Data {
        let data: Data
        let response: URLResponse

        do {
            (data, response) = try await session.data(for: request)
        } catch let urlError as URLError {
            print("❌ Network error: \(urlError.localizedDescription)")
            throw SpotifyError.from(urlError: urlError)
        } catch {
            print("❌ Unexpected error: \(error.localizedDescription)")
            throw SpotifyError.networkError(error)
        }

        // Validate HTTP status code.
        guard let httpResponse = response as? HTTPURLResponse else {
            throw SpotifyError.invalidResponse
        }

        let statusCode = httpResponse.statusCode
        print("📦 Response status: \(statusCode)")

        switch statusCode {
        case 200...299:
            return data

        case 401:
            print("❌ Authentication failed (401)")
            throw SpotifyError.authenticationFailed

        case 429:
            print("❌ Rate limited (429)")
            throw SpotifyError.rateLimited

        default:
            print("❌ API error (\(statusCode))")
            // Try to decode error message from Spotify
            if let errorJson = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                print("📛 Spotify error response: \(errorJson)")
            }
                
            // Try to get the error message as a string
            if let errorString = String(data: data, encoding: .utf8) {
                print("📛 Raw error response: \(errorString)")
            }

            throw SpotifyError.apiError(statusCode: statusCode, message: nil)
        }
    }
}
