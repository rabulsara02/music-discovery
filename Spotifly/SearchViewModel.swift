//
//  SearchViewModel.swift
//  Spotifly
//
//  MVVM ViewModel for the search feature. Sits between the SwiftUI View layer
//  and SpotifyService, owning all search-related state and business logic so
//  that views remain thin, declarative, and free of networking code.
//
//  ── How the reactive search pipeline works ────────────────────────────
//
//  1. The user types into a search bar bound to `searchQuery` (@Published).
//  2. Combine observes every change to `searchQuery` via the $searchQuery
//     publisher. Two operators clean up the stream before it reaches the
//     networking layer:
//       • .debounce(for: 0.5)  — waits 500 ms of silence after the last
//         keystroke before emitting, so typing "Taylor Swift" fires ONE
//         request instead of twelve (one per character).
//       • .removeDuplicates() — if the debounced value is the same as the
//         previous emission (e.g. the user typed and then deleted a space),
//         the duplicate is dropped entirely.
//  3. The sink subscriber receives the de-noised query and calls
//     performSearch(), which cancels any in-flight request, creates a new
//     async Task, and updates the @Published properties that the View
//     observes (tracks, isLoading, errorMessage).
//
//  ── Why cancel the previous Task? ─────────────────────────────────────
//
//  Without cancellation, a fast typer could have multiple searches in flight
//  at once. If the earlier (stale) request finishes after the latest one,
//  it would overwrite the UI with outdated results — a classic race condition.
//  Cancelling the old Task before creating a new one guarantees that only the
//  most recent query's results ever reach the screen.
//
//  ── @MainActor ────────────────────────────────────────────────────────
//
//  The entire class is annotated @MainActor so every property mutation
//  (tracks, isLoading, errorMessage) is guaranteed to happen on the main
//  thread. This is required because SwiftUI can only process UI updates on
//  the main thread, and without @MainActor the async Task's completion
//  could land on an arbitrary background thread.
//

import Foundation
import Combine

/// ViewModel that manages search state and coordinates with `SpotifyService`.
///
/// Owns the search query, result list, loading flag, and error message.
/// The View simply binds to these `@Published` properties — when the
/// ViewModel updates them, SwiftUI re-renders automatically.
///
/// ```swift
/// struct SearchView: View {
///     @StateObject private var viewModel = SearchViewModel()
///
///     var body: some View {
///         TextField("Search", text: $viewModel.searchQuery)
///         ForEach(viewModel.tracks) { track in
///             Text(track.name)
///         }
///     }
/// }
/// ```
@MainActor
final class SearchViewModel: ObservableObject {

    // MARK: - Published State (observed by the View)

    /// The current list of search results. Empty until the user types a query
    /// and the API responds. The View iterates this array to build track rows.
    @Published var tracks: [Track] = []

    /// The live search text bound to the search bar via two-way `$` binding.
    /// Combine observes changes to this property and triggers a debounced search.
    @Published var searchQuery: String = ""

    /// `true` while an API request is in flight. The View uses this to show
    /// or hide a loading spinner.
    @Published var isLoading: Bool = false

    /// A user-facing error message, or `nil` when there is no error.
    /// When non-nil, the View should display an alert or inline banner.
    @Published var errorMessage: String?

    // MARK: - Private State

    /// A handle to the currently running search Task. Stored so it can be
    /// cancelled when a newer search supersedes it, preventing race conditions
    /// where a stale response overwrites fresher results.
    private var searchTask: Task<Void, Never>?

    /// Storage for Combine subscriptions. The debounce pipeline lives here
    /// for the lifetime of the ViewModel — when the ViewModel is deallocated,
    /// the subscriptions are automatically cancelled.
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Initializer

    /// Sets up the Combine pipeline that turns raw keystrokes into debounced,
    /// deduplicated search requests.
    init() {
        $searchQuery
            // Wait 500 ms after the user stops typing before emitting.
            // This prevents firing a request on every single keystroke.
            .debounce(for: .seconds(0.5), scheduler: RunLoop.main)

            // Drop consecutive duplicate values so we don't re-run the
            // same search if the debounced output hasn't actually changed.
            .removeDuplicates()

            // Subscribe to the cleaned-up stream. Each emission triggers
            // a search (or clears results if the query is too short).
            .sink { [weak self] query in
                guard let self else { return }

                // Require at least 2 characters to avoid overly broad
                // queries that return meaningless results and waste quota.
                if query.count >= 3 {
                    self.performSearch()
                } else {
                    // Query is empty or a single character — reset state.
                    self.tracks = []
                    self.errorMessage = nil
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Public Methods

    /// Executes a search against the Spotify API using the current `searchQuery`.
    ///
    /// - Cancels any in-flight search to avoid race conditions.
    /// - Validates that the query is long enough before hitting the network.
    /// - Updates `tracks`, `isLoading`, and `errorMessage` based on the outcome.
    func performSearch() {
        // Cancel the previous request so only the latest query wins.
        searchTask?.cancel()

        // Guard against empty or single-character queries.
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 3 else {
            tracks = []
            return
        }

        isLoading = true
        errorMessage = nil

        searchTask = Task {
            do {
                let results = try await SpotifyService.shared.searchTracks(query: trimmed)

                // Check for cancellation before updating UI state.
                // If this Task was cancelled while the network call was
                // in progress, we discard the response silently.
                guard !Task.isCancelled else { return }

                tracks = results
                isLoading = false
            } catch {
                guard !Task.isCancelled else { return }

                // Map to SpotifyError for a user-friendly description,
                // falling back to the raw localizedDescription.
                if let spotifyError = error as? SpotifyError {
                    errorMessage = spotifyError.errorDescription
                } else {
                    errorMessage = error.localizedDescription
                }

                tracks = []
                isLoading = false
            }
        }
    }

    /// Resets the search feature to its initial, empty state.
    ///
    /// Call this when the user taps a "clear" button or navigates away
    /// from the search screen.
    func clearSearch() {
        searchTask?.cancel()
        searchQuery = ""
        tracks = []
        errorMessage = nil
    }

    /// Retries the most recent search after an error.
    ///
    /// Clears the error message first so the loading state is visible,
    /// then re-executes the current query.
    func retry() {
        errorMessage = nil
        performSearch()
    }
}
