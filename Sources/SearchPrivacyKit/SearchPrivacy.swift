/// What an `add` or `remove` did.
public enum ChangeResult: Equatable, Sendable {
    /// The list changed, and reading it back confirmed the change.
    case changed
    /// The path was already in the requested state.
    case unchanged
    /// The path is not in the list itself, but this entry already covers it.
    case coveredBy(String)
}

/// Changes the Search Privacy list and checks every change by reading it back.
public struct SearchPrivacy {
    public let store: any ExclusionStore

    public init(store: any ExclusionStore) {
        self.store = store
    }

    public func list() throws(SearchPrivacyError) -> [String] {
        try store.exclusions()
    }

    /// The list entry that excludes `path`: the path itself or a folder that contains it.
    public func coveringEntry(for path: String) throws(SearchPrivacyError) -> String? {
        Self.coveringEntry(for: path, in: try store.exclusions())
    }

    public static func coveringEntry(for path: String, in list: [String]) -> String? {
        list
            .filter { path == $0 || path.hasPrefix($0.hasSuffix("/") ? $0 : $0 + "/") }
            .max(by: { $0.count < $1.count })
    }

    /// Adds a canonical path. Nothing is called when a list entry already covers it.
    public func add(_ path: String) throws(SearchPrivacyError) -> ChangeResult {
        let before = try store.exclusions()
        if before.contains(path) {
            return .unchanged
        }
        if let parent = Self.coveringEntry(for: path, in: before) {
            return .coveredBy(parent)
        }
        try store.setExclusion(path, excluded: true)
        let after = try store.exclusions()
        guard after.contains(path) else {
            throw .notApplied(path: path, excluded: true)
        }
        try Self.checkKept(before, in: after, changing: path)
        return .changed
    }

    /// Removes a canonical path that is in the list.
    public func remove(_ path: String) throws(SearchPrivacyError) -> ChangeResult {
        let before = try store.exclusions()
        guard before.contains(path) else {
            return .unchanged
        }
        try store.setExclusion(path, excluded: false)
        let after = try store.exclusions()
        guard !after.contains(path) else {
            throw .notApplied(path: path, excluded: false)
        }
        try Self.checkKept(before.filter { $0 != path }, in: after, changing: path)
        return .changed
    }

    private static func checkKept(
        _ expected: [String], in after: [String], changing path: String
    ) throws(SearchPrivacyError) {
        let remaining = Set(after)
        let lost = expected.filter { !remaining.contains($0) }
        if !lost.isEmpty {
            throw .unrelatedEntriesRemoved(path: path, entries: lost)
        }
    }
}
