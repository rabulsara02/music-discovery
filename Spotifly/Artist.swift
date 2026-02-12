//
//  Artist.swift
//  Spotifly
//
//  Data model representing a single artist from the Spotify Web API.
//  Maps to the simplified Artist object nested inside Track, Album,
//  and search-result responses.
//

import Foundation

/// A music artist from the Spotify catalog.
///
/// `Artist` appears in two main contexts: as an entry in a `Track`'s
/// `artists` array (where the first element is the primary credited artist),
/// and as a standalone result in search queries. The struct is intentionally
/// lightweight — it carries only the fields needed for display and
/// identification so it can be decoded quickly and embedded in parent models
/// without unnecessary overhead.
///
/// Conforms to:
/// - `Codable`      — JSON decoding/encoding against the Spotify Web API.
/// - `Identifiable` — SwiftUI list diffing via the Spotify-assigned `id`.
/// - `Hashable`     — Use in sets and as dictionary keys.
/// - `Equatable`    — Value-based equality checks.
struct Artist: Codable, Identifiable, Hashable, Equatable {

    /// Spotify's unique identifier for the artist (e.g. `"06HL4z0CvFAxyc27GXpf02"`).
    let id: String

    /// Display name of the artist (e.g. `"Taylor Swift"`).
    let name: String
}

// MARK: - Preview Mock Data

extension Artist {

    /// A sample `Artist` populated with realistic placeholder data.
    ///
    /// Use this in SwiftUI previews and unit tests to render artist
    /// information without making network calls.
    static var mockArtist: Artist {
        Artist(
            id: "artist1",
            name: "Taylor Swift"
        )
    }
}
