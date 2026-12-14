/// A named group of folders that change often and are rarely searched.
public struct Preset: Sendable, Equatable {
    public let name: String
    public let summary: String
    /// Paths that start with `~/`. Folders that do not exist are skipped.
    public let paths: [String]

    public init(name: String, summary: String, paths: [String]) {
        self.name = name
        self.summary = summary
        self.paths = paths
    }
}

extension Preset {
    public static let all: [Preset] = [ai, toolchains, vm]

    public static func named(_ name: String) -> Preset? {
        all.first { $0.name == name }
    }

    /// Data folders of coding agents and AI editors.
    public static let ai = Preset(
        name: "ai",
        summary: "Coding agents and AI editors: transcripts, worktrees, caches",
        paths: [
            "~/.claude",
            "~/.codex",
            "~/.gemini",
            "~/.copilot",
            "~/.cursor",
            "~/.grok",
            "~/.kiro",
            "~/.windsurf",
            "~/.local/share/opencode",
            "~/Library/Application Support/Claude",
            "~/Library/Application Support/Codex",
            "~/Library/Application Support/Cursor",
            "~/Library/Application Support/Antigravity",
            "~/Library/Application Support/Windsurf",
            "~/Library/Application Support/Kiro",
        ]
    )

    /// Package caches and toolchains that build tools write to.
    public static let toolchains = Preset(
        name: "toolchains",
        summary: "Package caches and toolchains: cargo, rustup, gradle, npm, pnpm, Xcode DerivedData",
        paths: [
            "~/.cargo",
            "~/.rustup",
            "~/.gradle",
            "~/.m2",
            "~/.npm",
            "~/.pnpm-store",
            "~/Library/pnpm",
            "~/.bun",
            "~/.deno",
            "~/.nvm",
            "~/.pyenv",
            "~/.rbenv",
            "~/.local/share/mise",
            "~/go/pkg",
            "~/.cache",
            "~/Library/Developer/Xcode/DerivedData",
        ]
    )

    /// Disk images of virtual machines and container runtimes.
    public static let vm = Preset(
        name: "vm",
        summary: "Virtual machine and container disk images: OrbStack, Docker, Colima, Lima, UTM",
        paths: [
            "~/.orbstack",
            "~/.colima",
            "~/.lima",
            "~/Library/Containers/com.docker.docker",
            "~/Library/Containers/com.utmapp.UTM",
            "~/Library/Application Support/Kiri",
        ]
    )
}
