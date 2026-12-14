import Foundation

enum LibrarySortOrder: String, CaseIterable, Identifiable {
    case filename
    case newestAdded
    case oldestAdded

    var id: String { rawValue }

    var title: String {
        switch self {
        case .filename: return String(localized: "Filename")
        case .newestAdded: return String(localized: "Newest First")
        case .oldestAdded: return String(localized: "Oldest First")
        }
    }

    func sorted(_ tracks: [Track]) -> [Track] {
        tracks.sorted { left, right in
            if self != .filename, left.dateAdded != right.dateAdded {
                switch (left.dateAdded, right.dateAdded) {
                case let (leftDate?, rightDate?):
                    return self == .newestAdded ? leftDate > rightDate : leftDate < rightDate
                case (_?, nil): return true
                case (nil, _?): return false
                case (nil, nil): break
                }
            }
            let filenameOrder = left.url.lastPathComponent.localizedStandardCompare(right.url.lastPathComponent)
            if filenameOrder != .orderedSame {
                return filenameOrder == .orderedAscending
            }
            return left.url.standardizedFileURL.path < right.url.standardizedFileURL.path
        }
    }
}
