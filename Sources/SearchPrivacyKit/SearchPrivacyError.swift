/// Errors from reading or changing the Spotlight Search Privacy list.
public enum SearchPrivacyError: Error, Equatable, CustomStringConvertible {
    /// This version of macOS does not provide the CoreServices functions.
    case unavailable(String)
    /// The path cannot be excluded.
    case invalidPath(String)
    /// The list could not be read.
    case readFailed(String)
    /// CoreServices refused the change.
    case setFailed(path: String, excluded: Bool, status: Int32)
    /// The call succeeded, but reading the list back did not show the change.
    case notApplied(path: String, excluded: Bool)
    /// Entries other than the changed one disappeared from the list.
    case unrelatedEntriesRemoved(path: String, entries: [String])

    public var description: String {
        switch self {
        case .unavailable(let reason):
            return "Spotlight exclusions are not available on this macOS: \(reason)"
        case .invalidPath(let reason):
            return reason
        case .readFailed(let reason):
            return "cannot read the exclusion list: \(reason)"
        case .setFailed(let path, let excluded, let status):
            return "cannot \(excluded ? "add" : "remove") \(path) (status \(status))"
        case .notApplied(let path, let excluded):
            return "\(excluded ? "added" : "removed") \(path), but the list did not change"
        case .unrelatedEntriesRemoved(let path, let entries):
            return "changing \(path) also removed: \(entries.joined(separator: ", "))"
        }
    }
}
