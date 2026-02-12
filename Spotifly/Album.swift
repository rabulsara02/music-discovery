//
//  Album.swift
//  Spotifly
//
//  Data models representing an album and its artwork from the Spotify Web API.
//  Maps to the simplified Album object nested inside Track responses and to
//  the Image object used across multiple Spotify API endpoints.
//

import Foundation

// MARK: - SpotifyImage

/// A single artwork image returned by the Spotify Web API.
///
/// Spotify provides album art, artist photos, and playlist covers in
/// multiple resolutions. Each `SpotifyImage` represents one size variant.
/// The `height` and `width` are optional because certain API responses
/// (e.g. user-uploaded playlist covers) may omit dimension metadata.
///
/// Conforms to:
/// - `Codable`   — JSON decoding/encoding against the Spotify Web API.
/// - `Hashable`  — Use in sets and as dictionary keys.
/// - `Equatable` — Value-based equality checks.
struct SpotifyImage: Codable, Hashable, Equatable {

    /// Fully-qualified URL pointing to the image resource on Spotify's CDN.
    let url: String

    /// Pixel height of the image, or `nil` if not provided by the API.
    let height: Int?

    /// Pixel width of the image, or `nil` if not provided by the API.
    let width: Int?
}

// MARK: - Album

/// An album from the Spotify catalog.
///
/// `Album` appears primarily as a nested object inside `Track` responses,
/// providing the album name and artwork needed for track-row UI. It carries
/// an array of `SpotifyImage` entries at different resolutions so the app
/// can pick the most appropriate size for each context (e.g. a small
/// thumbnail in a list row vs. a large hero image on the detail screen).
///
/// Conforms to:
/// - `Codable`      — JSON decoding/encoding against the Spotify Web API.
/// - `Identifiable` — SwiftUI list diffing via the Spotify-assigned `id`.
/// - `Hashable`     — Use in sets and as dictionary keys.
/// - `Equatable`    — Value-based equality checks.
struct Album: Codable, Identifiable, Hashable, Equatable {

    /// Spotify's unique identifier for the album (e.g. `"2QJmrSgbdM35R67eoGQo4j"`).
    let id: String

    /// Display name of the album (e.g. `"1989"`).
    let name: String

    /// Available artwork for the album, ordered from largest to smallest.
    /// Spotify typically provides three sizes: 640px, 300px, and 64px.
    let images: [SpotifyImage]

    // MARK: - Computed Properties

    /// URL string for the album's primary artwork.
    ///
    /// Returns the first (largest) image URL from the `images` array,
    /// or an empty string if no artwork is available. Consumers should
    /// handle the empty-string case by showing a placeholder image.
    var imageURL: String {
        images.first?.url ?? ""
    }
}

// MARK: - Preview Mock Data

extension Album {

    /// A sample `Album` populated with realistic placeholder data.
    ///
    /// Use this in SwiftUI previews and unit tests to render album
    /// information without making network calls.
    static var mockAlbum: Album {
        Album(
            id: "album1",
            name: "1989",
            images: [
                SpotifyImage(url: "https://i.scdn.co/image/ab67616d0000b273a1b8b4a3fc1c5e9b1c3b5e7d", height: 640, width: 640),
                SpotifyImage(url: "https://i.scdn.co/image/ab67616d00001e02a1b8b4a3fc1c5e9b1c3b5e7d", height: 300, width: 300),
                SpotifyImage(url: "https://i.scdn.co/image/ab67616d00004851a1b8b4a3fc1c5e9b1c3b5e7d", height: 64, width: 64)
            ]
        )
    }
}
