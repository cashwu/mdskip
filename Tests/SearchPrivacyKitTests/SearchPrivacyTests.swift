import Foundation
import Testing

@testable import SearchPrivacyKit

/// An in-memory store, so the tests never touch the real Search Privacy list.
final class FakeStore: ExclusionStore {
    var paths: [String]
    var setCalls: [(String, Bool)] = []
    /// When set, `setExclusion` also drops these entries, to simulate a broken write.
    var dropOnSet: [String] = []
    /// When true, `setExclusion` reports success but changes nothing.
    var ignoreSet = false

    init(_ paths: [String] = []) { self.paths = paths }

    func exclusions() throws(SearchPrivacyError) -> [String] { paths }

    func setExclusion(_ path: String, excluded: Bool) throws(SearchPrivacyError) {
        setCalls.append((path, excluded))
        if ignoreSet { return }
        if excluded {
            paths.append(path)
        } else {
            paths.removeAll { $0 == path }
        }
        paths.removeAll { dropOnSet.contains($0) }
    }
}

@Suite struct SearchPrivacyTests {
    @Test func addsAndVerifies() throws {
        let store = FakeStore(["/a"])
        let result = try SearchPrivacy(store: store).add("/b")
        #expect(result == .changed)
        #expect(store.paths == ["/a", "/b"])
    }

    @Test func addIsIdempotent() throws {
        let store = FakeStore(["/a"])
        #expect(try SearchPrivacy(store: store).add("/a") == .unchanged)
        #expect(store.setCalls.isEmpty)
    }

    @Test func addSkipsPathCoveredByParent() throws {
        let store = FakeStore(["/Users/me/Code"])
        let result = try SearchPrivacy(store: store).add("/Users/me/Code/app")
        #expect(result == .coveredBy("/Users/me/Code"))
        #expect(store.setCalls.isEmpty)
    }

    @Test func siblingWithSamePrefixIsNotCovered() {
        #expect(SearchPrivacy.coveringEntry(for: "/Users/me/CodeOld", in: ["/Users/me/Code"]) == nil)
    }

    @Test func closestParentWins() {
        let list = ["/Users", "/Users/me/Code"]
        #expect(SearchPrivacy.coveringEntry(for: "/Users/me/Code/app", in: list) == "/Users/me/Code")
    }

    @Test func addFailsWhenReadbackMissesThePath() {
        let store = FakeStore()
        store.ignoreSet = true
        #expect(throws: SearchPrivacyError.notApplied(path: "/b", excluded: true)) {
            try SearchPrivacy(store: store).add("/b")
        }
    }

    @Test func addFailsWhenAnotherEntryDisappears() {
        let store = FakeStore(["/a"])
        store.dropOnSet = ["/a"]
        #expect(throws: SearchPrivacyError.unrelatedEntriesRemoved(path: "/b", entries: ["/a"])) {
            try SearchPrivacy(store: store).add("/b")
        }
    }

    @Test func removesAndVerifies() throws {
        let store = FakeStore(["/a", "/b"])
        #expect(try SearchPrivacy(store: store).remove("/a") == .changed)
        #expect(store.paths == ["/b"])
    }

    @Test func removeOfMissingEntryDoesNothing() throws {
        let store = FakeStore(["/a"])
        #expect(try SearchPrivacy(store: store).remove("/b") == .unchanged)
        #expect(store.setCalls.isEmpty)
    }
}

@Suite struct PathResolverTests {
    let root: String

    init() throws {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("mdskip-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(
            at: base.appendingPathComponent("home/project"), withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: base.appendingPathComponent("home/file.txt").path, contents: nil)
        try FileManager.default.createSymbolicLink(
            atPath: base.appendingPathComponent("home/link").path,
            withDestinationPath: base.appendingPathComponent("home/project").path)
        root = (try PathResolver().resolve(base.path))
    }

    var resolver: PathResolver {
        PathResolver(currentDirectory: root + "/home", homeDirectory: root + "/home")
    }

    @Test func expandsTildeAndRelativePaths() throws {
        #expect(try resolver.resolve("~/project") == root + "/home/project")
        #expect(try resolver.resolve("project") == root + "/home/project")
        #expect(try resolver.resolve("./project/../project/") == root + "/home/project")
    }

    @Test func resolvesSymlinksInParents() throws {
        // /var is a symbolic link to /private/var, and Spotlight stores the real path.
        let resolved = try PathResolver().resolve(NSTemporaryDirectory())
        #expect(!resolved.hasPrefix("/var/"))
    }

    @Test func refusesSymlinkLeaf() {
        #expect(throws: SearchPrivacyError.invalidPath("refusing symbolic link: ~/link")) {
            try resolver.resolve("~/link")
        }
    }

    @Test func refusesFilesAndMissingPaths() {
        #expect(throws: SearchPrivacyError.invalidPath("not a directory: ~/file.txt")) {
            try resolver.resolve("~/file.txt")
        }
        #expect(throws: SearchPrivacyError.invalidPath("no such directory: ~/missing")) {
            try resolver.resolve("~/missing")
        }
    }
}

@Suite struct PresetTests {
    @Test func namesAreUniqueAndPathsStartWithHome() {
        #expect(Set(Preset.all.map(\.name)).count == Preset.all.count)
        for preset in Preset.all {
            #expect(preset.paths.allSatisfy { $0.hasPrefix("~/") }, "\(preset.name)")
            #expect(Set(preset.paths).count == preset.paths.count, "\(preset.name)")
        }
    }
}
