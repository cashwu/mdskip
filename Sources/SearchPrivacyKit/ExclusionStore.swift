import Foundation

/// Reads and changes the Spotlight Search Privacy list.
public protocol ExclusionStore {
    /// The absolute paths that Spotlight currently excludes.
    func exclusions() throws(SearchPrivacyError) -> [String]

    /// Adds `path` to the list when `excluded` is true, or removes it.
    func setExclusion(_ path: String, excluded: Bool) throws(SearchPrivacyError)
}

/// The store that System Settings uses.
///
/// It calls `_MDCopyExclusionList` and `_MDSetExclusion` in CoreServices.
/// Apple does not document these functions, so they are looked up at run time,
/// and `SearchPrivacyError.unavailable` is thrown when they are missing.
public struct CoreServicesStore: ExclusionStore {
    public static let frameworkPath =
        "/System/Library/Frameworks/CoreServices.framework/CoreServices"

    private typealias CopyList = @convention(c) () -> Unmanaged<CFTypeRef>?
    private typealias SetExclusion = @convention(c) (CFString, UInt8) -> Int32

    private let copyList: CopyList
    private let setExclusionFunction: SetExclusion

    public init(frameworkPath: String = CoreServicesStore.frameworkPath) throws(SearchPrivacyError) {
        guard let handle = dlopen(frameworkPath, RTLD_NOW) else {
            let reason = dlerror().map { String(cString: $0) } ?? "unknown error"
            throw .unavailable("cannot load \(frameworkPath): \(reason)")
        }
        guard let copy = dlsym(handle, "_MDCopyExclusionList") else {
            throw .unavailable("_MDCopyExclusionList is missing from CoreServices")
        }
        guard let set = dlsym(handle, "_MDSetExclusion") else {
            throw .unavailable("_MDSetExclusion is missing from CoreServices")
        }
        copyList = unsafeBitCast(copy, to: CopyList.self)
        setExclusionFunction = unsafeBitCast(set, to: SetExclusion.self)
    }

    public func exclusions() throws(SearchPrivacyError) -> [String] {
        // The call can return NULL right after a change, so retry a few times.
        for attempt in 1...3 {
            if let value = copyList()?.takeRetainedValue() {
                guard CFGetTypeID(value) == CFArrayGetTypeID(), let paths = value as? [String] else {
                    throw .readFailed("the exclusion list is not an array of strings")
                }
                return paths
            }
            usleep(useconds_t(100_000 * attempt))
        }
        throw .readFailed("_MDCopyExclusionList returned NULL three times")
    }

    public func setExclusion(_ path: String, excluded: Bool) throws(SearchPrivacyError) {
        let status = setExclusionFunction(path as CFString, excluded ? 1 : 0)
        guard status == 0 else {
            throw .setFailed(path: path, excluded: excluded, status: status)
        }
    }
}
