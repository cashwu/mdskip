import Foundation
import SearchPrivacyKit

let toolName = "mdskip"
let version = "0.1.0"

enum ExitCode: Int32 {
    case success = 0
    case failure = 1
    case notExcluded = 2
    case unavailable = 3
    case usage = 64
}

let usage = """
    \(toolName) \(version): manage the folders that Spotlight does not index
    (System Settings > Spotlight > Search Privacy).

    USAGE
      \(toolName) list                       Print every excluded folder
      \(toolName) add <folder>...            Exclude folders
      \(toolName) remove <folder>...         Stop excluding folders
      \(toolName) check <folder>...          Show whether folders are excluded
      \(toolName) presets                    Show the presets and their folders on this Mac
      \(toolName) preset <name>...           Exclude the folders of a preset that exist

    OPTIONS
      -n, --dry-run   With add, remove or preset: show what would change
      -h, --help      Show this help
      --version       Show the version

    PRESETS
    \(Preset.all.map { "  \($0.name.padding(toLength: 12, withPad: " ", startingAt: 0))\($0.summary)" }.joined(separator: "\n"))

    EXIT STATUS
      0 success, 1 failure, 2 check found a folder that is indexed,
      3 this macOS does not provide the functions, 64 invalid arguments

    """

func fail(_ message: String, _ code: ExitCode = .failure) -> Never {
    FileHandle.standardError.write(Data("\(toolName): \(message)\n".utf8))
    exit(code.rawValue)
}

func code(for error: SearchPrivacyError) -> ExitCode {
    if case .unavailable = error { return .unavailable }
    return .failure
}

func makePrivacy() -> SearchPrivacy {
    do throws(SearchPrivacyError) {
        return SearchPrivacy(store: try CoreServicesStore())
    } catch {
        fail(error.description, code(for: error))
    }
}

// MARK: - Arguments

var arguments = Array(CommandLine.arguments.dropFirst())
if arguments.contains("-h") || arguments.contains("--help") || arguments.first == "help" {
    print(usage, terminator: "")
    exit(ExitCode.success.rawValue)
}
if arguments.contains("--version") {
    print(version)
    exit(ExitCode.success.rawValue)
}
let dryRun = arguments.contains("-n") || arguments.contains("--dry-run")
arguments.removeAll { $0 == "-n" || $0 == "--dry-run" }
if let option = arguments.first(where: { $0.hasPrefix("-") && $0 != "-" }) {
    fail("unknown option: \(option)\nRun '\(toolName) --help' for usage.", .usage)
}
guard let command = arguments.first else {
    print(usage, terminator: "")
    exit(ExitCode.usage.rawValue)
}
let operands = Array(arguments.dropFirst())
let resolver = PathResolver()

func requireOperands(_ what: String) {
    if operands.isEmpty {
        fail("\(command) needs at least one \(what)\nRun '\(toolName) --help' for usage.", .usage)
    }
}

/// Resolves a folder that exists; for one that does not, falls back to its absolute path.
func canonicalOrAbsolute(_ raw: String) -> String {
    (try? resolver.resolve(raw)) ?? resolver.absolute(raw)
}

// MARK: - Commands

/// Adds canonical paths and prints one line for each. Returns false if any failed.
func add(_ paths: [String], privacy: SearchPrivacy) -> Bool {
    var ok = true
    for path in paths {
        do throws(SearchPrivacyError) {
            if dryRun {
                let list = try privacy.list()
                if list.contains(path) {
                    print("already excluded: \(path)")
                } else if let parent = SearchPrivacy.coveringEntry(for: path, in: list) {
                    print("covered by \(parent): \(path)")
                } else {
                    print("would add: \(path)")
                }
                continue
            }
            switch try privacy.add(path) {
            case .changed: print("added: \(path)")
            case .unchanged: print("already excluded: \(path)")
            case .coveredBy(let parent): print("covered by \(parent): \(path)")
            }
        } catch {
            if case .unavailable = error { fail(error.description, .unavailable) }
            FileHandle.standardError.write(Data("\(toolName): \(error)\n".utf8))
            ok = false
        }
    }
    return ok
}

func runList() -> ExitCode {
    do throws(SearchPrivacyError) {
        for path in try makePrivacy().list() { print(path) }
        return .success
    } catch {
        fail(error.description, code(for: error))
    }
}

func runAdd() -> ExitCode {
    requireOperands("folder")
    var paths: [String] = []
    var ok = true
    for raw in operands {
        do throws(SearchPrivacyError) {
            paths.append(try resolver.resolve(raw))
        } catch {
            FileHandle.standardError.write(Data("\(toolName): \(error)\n".utf8))
            ok = false
        }
    }
    if !paths.isEmpty && !add(paths, privacy: makePrivacy()) { ok = false }
    return ok ? .success : .failure
}

func runRemove() -> ExitCode {
    requireOperands("folder")
    let privacy = makePrivacy()
    var ok = true
    for raw in operands {
        // A folder that no longer exists can still be in the list, so do not require it.
        let path = canonicalOrAbsolute(raw)
        do throws(SearchPrivacyError) {
            let list = try privacy.list()
            if !list.contains(path) {
                if let parent = SearchPrivacy.coveringEntry(for: path, in: list) {
                    print("not in the list, but \(parent) still excludes it: \(path)")
                } else {
                    print("not in the list: \(path)")
                }
                continue
            }
            if dryRun {
                print("would remove: \(path)")
                continue
            }
            _ = try privacy.remove(path)
            print("removed: \(path)")
        } catch {
            if case .unavailable = error { fail(error.description, .unavailable) }
            FileHandle.standardError.write(Data("\(toolName): \(error)\n".utf8))
            ok = false
        }
    }
    return ok ? .success : .failure
}

func runCheck() -> ExitCode {
    requireOperands("folder")
    let list: [String]
    do throws(SearchPrivacyError) {
        list = try makePrivacy().list()
    } catch {
        fail(error.description, code(for: error))
    }
    var allExcluded = true
    for raw in operands {
        let path = canonicalOrAbsolute(raw)
        switch SearchPrivacy.coveringEntry(for: path, in: list) {
        case path?:
            print("excluded: \(path)")
        case let parent?:
            print("excluded by \(parent): \(path)")
        case nil:
            print("indexed: \(path)")
            allExcluded = false
        }
    }
    return allExcluded ? .success : .notExcluded
}

/// The folders of a preset on this Mac, with the reason each one is skipped.
func folders(of preset: Preset) -> [(path: String, skip: String?)] {
    preset.paths.map { raw in
        let absolute = resolver.absolute(raw)
        do throws(SearchPrivacyError) {
            return (try resolver.resolve(raw), nil)
        } catch {
            var isDirectory: ObjCBool = false
            let exists = FileManager.default.fileExists(atPath: absolute, isDirectory: &isDirectory)
            return (absolute, exists ? error.description : "not on this Mac")
        }
    }
}

func runPresets() -> ExitCode {
    let list: [String]
    do throws(SearchPrivacyError) {
        list = try makePrivacy().list()
    } catch {
        fail(error.description, code(for: error))
    }
    for (index, preset) in Preset.all.enumerated() {
        if index > 0 { print("") }
        print("\(preset.name): \(preset.summary)")
        for folder in folders(of: preset) {
            let state: String
            if let skip = folder.skip {
                state = "-  \(folder.path)  (\(skip))"
            } else if let parent = SearchPrivacy.coveringEntry(for: folder.path, in: list) {
                state = "✓  \(folder.path)" + (parent == folder.path ? "" : "  (by \(parent))")
            } else {
                state = "·  \(folder.path)  (indexed)"
            }
            print("  \(state)")
        }
    }
    print("\n✓ excluded   · indexed, '\(toolName) preset <name>' adds it   - skipped")
    return .success
}

func runPreset() -> ExitCode {
    requireOperands("preset name")
    var presets: [Preset] = []
    for name in operands {
        guard let preset = Preset.named(name) else {
            fail(
                "unknown preset: \(name) (choose from \(Preset.all.map(\.name).joined(separator: ", ")))",
                .usage)
        }
        presets.append(preset)
    }
    let privacy = makePrivacy()
    var paths: [String] = []
    for preset in presets {
        for folder in folders(of: preset) {
            if let skip = folder.skip {
                if skip != "not on this Mac" { print("skipped (\(skip)): \(folder.path)") }
            } else if !paths.contains(folder.path) {
                paths.append(folder.path)
            }
        }
    }
    if paths.isEmpty {
        print("none of the folders in this preset are on this Mac")
        return .success
    }
    return add(paths, privacy: privacy) ? .success : .failure
}

let result: ExitCode
switch command {
case "list", "ls": result = runList()
case "add": result = runAdd()
case "remove", "rm": result = runRemove()
case "check": result = runCheck()
case "presets": result = runPresets()
case "preset": result = runPreset()
default: fail("unknown command: \(command)\nRun '\(toolName) --help' for usage.", .usage)
}
exit(result.rawValue)
