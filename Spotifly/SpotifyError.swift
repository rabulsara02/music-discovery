//
//  SpotifyError.swift
//  Spotifly
//
//  Unified error type for every failure that can occur while interacting
//  with the Spotify Web API — from malformed URLs and network timeouts
//  to authentication issues and rate-limiting.
//

import Foundation

/// A strongly-typed error representing every failure mode the app can
/// encounter when communicating with the Spotify Web API.
///
/// `SpotifyError` conforms to `LocalizedError` so each case provides a
/// user-friendly `errorDescription` that can be surfaced directly in
/// alert dialogs and error banners without additional formatting.
///
/// Usage:
/// ```swift
/// do {
///     let tracks = try await spotifyService.search(query: "Taylor Swift")
/// } catch let error as SpotifyError {
///     showAlert(error.errorDescription ?? "Something went wrong.")
/// }
/// ```
enum SpotifyError: Error, LocalizedError {

    /// The constructed URL was malformed or `nil`.
    case invalidURL

    /// A transport-level failure occurred (no connectivity, DNS, TLS, etc.).
    /// Wraps the underlying `Error` for logging while presenting a friendly message.
    case networkError(Error)

    /// The server returned a response that could not be interpreted
    /// (e.g. unexpected status code with no parseable body).
    case invalidResponse

    /// JSON decoding failed — typically a schema mismatch between the
    /// API response and our Codable models.
    /// Wraps the underlying `DecodingError` for debugging.
    case decodingError(Error)

    /// The OAuth token request failed or the existing token was rejected.
    case authenticationFailed

    /// Spotify returned HTTP 429 — the app has exceeded the rate limit
    /// and should back off before retrying.
    case rateLimited

    /// A non-success HTTP status code was returned by the API.
    /// Carries the status code and an optional message from the response body.
    case apiError(statusCode: Int, message: String?)

    /// The requested track does not have a 30-second preview clip.
    case noPreviewAvailable

    /// A catch-all for errors that don't fit the other cases.
    /// Carries a freeform description for logging.
    case unknown(String)

    // MARK: - LocalizedError

    /// A user-friendly message describing what went wrong.
    ///
    /// Every message is written to be safe to display directly in the UI —
    /// no raw status codes or stack traces, just plain-language guidance.
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL. Please try again."

        case .networkError(let underlying):
            return "Network error: \(underlying.localizedDescription)"

        case .invalidResponse:
            return "We received an unexpected response from Spotify. Please try again."

        case .decodingError(let underlying):
            return "Failed to process the server response: \(underlying.localizedDescription)"

        case .authenticationFailed:
            return "Failed to authenticate with Spotify. Please check your credentials and try again."

        case .rateLimited:
            return "Too many requests. Please wait a moment and try again."

        case .apiError(let statusCode, let message):
            if let message {
                return "Spotify API error (\(statusCode)): \(message)"
            }
            return "Spotify API error (\(statusCode)). Please try again."

        case .noPreviewAvailable:
            return "This track doesn't have a preview available."

        case .unknown(let description):
            return "Something went wrong: \(description)"
        }
    }

    // MARK: - URLError Mapping

    /// Converts a `URLError` into the most appropriate `SpotifyError` case.
    ///
    /// Call this in your networking layer's catch block to translate
    /// low-level transport failures into errors the UI layer already
    /// knows how to display.
    ///
    /// ```swift
    /// } catch let urlError as URLError {
    ///     throw SpotifyError.from(urlError: urlError)
    /// }
    /// ```
    ///
    /// - Parameter urlError: The `URLError` thrown by `URLSession`.
    /// - Returns: A `SpotifyError` with a user-friendly description.
    static func from(urlError: URLError) -> SpotifyError {
        switch urlError.code {
        case .notConnectedToInternet:
            return .networkError(urlError)

        case .timedOut:
            return .networkError(urlError)

        case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
            return .networkError(urlError)

        case .networkConnectionLost:
            return .networkError(urlError)

        case .secureConnectionFailed, .serverCertificateUntrusted:
            return .networkError(urlError)

        case .cancelled:
            return .unknown("The request was cancelled.")

        default:
            return .networkError(urlError)
        }
    }
}
