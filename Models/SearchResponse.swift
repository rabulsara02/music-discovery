//
//  SearchResponse.swift
//  Spotifly
//
//  Wrapper models for decoding the Spotify Search API response.
//  Endpoint: GET /v1/search?q={query}&type=track
//

import Foundation

// MARK: - Top-Level Response

/// Top-level response returned by the Spotify Search API.
///
/// Spotify wraps search results in a nested structure keyed by media type.
/// For a track search the JSON looks like:
///
/// ```json
/// {
///   "tracks": {
///     "items": [ ... ],
///     "total": 500,
///     "limit": 20,
///     "offset": 0
///   }
/// }
/// ```
///
/// `SearchResponse` mirrors that outer shell so `JSONDecoder` can navigate
/// straight to the `tracks` payload in a single decode call.
struct SearchResponse: Codable {

    /// The paginated container holding the matched tracks.
    let tracks: TracksResponse
}

// MARK: - Tracks Payload

/// Paginated list of tracks returned inside a `SearchResponse`.
///
/// Contains the actual `Track` objects plus pagination metadata that the
/// app can use to implement infinite scrolling or "load more" behavior.
struct TracksResponse: Codable {

    /// The array of track objects for the current page of results.
    let items: [Track]

    /// Total number of tracks matching the query across all pages.
    let total: Int

    /// Maximum number of items returned per page (mirrors the `limit` query parameter).
    let limit: Int

    /// Zero-based index of the first item in this page within the full result set.
    let offset: Int
}
