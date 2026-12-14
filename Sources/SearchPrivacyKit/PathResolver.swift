import Foundation

/// Turns a path from the command line into the form Spotlight stores:
/// absolute, with `~` expanded and symbolic links resolved.
public struct PathResolver: Sendable {
    public var currentDirectory: String
    public var homeDirectory: String

    public init(
        currentDirectory: String = FileManager.default.currentDirectoryPath,
        homeDirectory: String = NSHomeDirectory()
    ) {
        self.currentDirectory = currentDirectory
        self.homeDirectory = homeDirectory
    }

    /// Expands `~` and makes the path absolute, without touching the disk.
    public func absolute(_ raw: String) -> String {
        var path = raw
        if path == "~" {
            path = homeDirectory
        } else if path.hasPrefix("~/") {
            path = homeDirectory + path.dropFirst()
        }
        if !path.hasPrefix("/") {
            path = currentDirectory + "/" + path
        }
        let standardized = (path as NSString).standardizingPath
        return standardized.isEmpty ? "/" : standardized
    }

    /// Resolves an existing directory to its canonical path.
    ///
    /// A path whose last component is a symbolic link is refused,
    /// because Spotlight would exclude the link's target instead.
    public func resolve(_ raw: String) throws(SearchPrivacyError) -> String {
        guard !raw.trimmingCharacters(in: .whitespaces).isEmpty else {
            throw .invalidPath("path is empty")
        }
        let path = absolute(raw)
        var info = stat()
        guard lstat(path, &info) == 0 else {
            throw .invalidPath("no such directory: \(raw)")
        }
        switch info.st_mode & S_IFMT {
        case S_IFLNK:
            throw .invalidPath("refusing symbolic link: \(raw)")
        case S_IFDIR:
            break
        default:
            throw .invalidPath("not a directory: \(raw)")
        }
        guard let pointer = realpath(path, nil) else {
            throw .invalidPath("cannot resolve \(raw): \(String(cString: strerror(errno)))")
        }
        defer { free(pointer) }
        return String(cString: pointer)
    }
}
