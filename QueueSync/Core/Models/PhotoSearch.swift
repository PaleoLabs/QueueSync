//
//  PhotoSearch.swift
//  QueueSync › Core › Models
//
//  PURPOSE
//  What the search field of the sidebar's Photos browser and of a player's
//  Photos tab finds (#316, #315). Ignores case and accents, like every other
//  search.
//
//  HOW IT FITS
//  `PhotoBrowserView` narrows both its lists with `filter`, copying
//  `PodcastSearch`. `DevicePhotosView` lists only albums, so it uses `albums`.
//

import Foundation

/// Finds photos and albums by what's typed in a search field.
enum PhotoSearch {

    /// The albums whose name contains the text, whole, and those with a photo
    /// whose file name does (they keep only the matching photos). The photos
    /// are those of all these albums and every other match, for All Photos.
    /// Blank text matches everything.
    ///
    /// - Parameters:
    ///   - library: The library to search.
    ///   - text: What was typed.
    /// - Returns: What was found, in the library's order.
    static func filter(_ library: PhotoLibraryContents, matching text: String) -> PhotoLibraryContents {
        let query = text.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return library }
        // Each photo is checked once, however many albums hold it.
        let matching = Set(library.assets.lazy.filter { $0.displayName.localizedStandardContains(query) }.map(\.id))
        let albums = library.albums.compactMap { album -> PhotoAlbum? in
            if album.title.localizedStandardContains(query) { return album }
            let photos = album.assetIDs.filter(matching.contains)
            return photos.isEmpty ? nil
                : PhotoAlbum(id: album.id, title: album.title, kind: album.kind, folderPath: album.folderPath,
                             assetIDs: photos)
        }
        let found = matching.union(albums.flatMap(\.assetIDs))
        return PhotoLibraryContents(assets: library.assets.filter { found.contains($0.id) }, albums: albums)
    }

    /// The albums whose name, or the name of a folder they're in, contains
    /// the text. Blank text matches every album.
    static func albums(_ albums: [PhotoAlbum], matching text: String) -> [PhotoAlbum] {
        let query = text.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return albums }
        return albums.filter { album in
            ([album.title] + album.folderPath).contains { $0.localizedStandardContains(query) }
        }
    }
}

extension PhotoAsset {
    /// The original file name, or "Photo" when Photos doesn't know it.
    var displayName: String { originalFileName ?? "Photo" }
}
