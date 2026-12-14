# mdskip

[繁體中文](README.zh-TW.md)

Manage the folders that Spotlight does not index, from the command line.

macOS lets you exclude folders from Spotlight only by hand, in
**System Settings > Spotlight > Search Privacy**.
`mdutil` can turn indexing off for a whole volume, but not for one folder.
`mdskip` edits the same Search Privacy list that System Settings does,
so you can script it, and it comes with presets for the folders
that developer tools and coding agents keep rewriting.

```console
$ mdskip preset ai
added: /Users/me/.claude
added: /Users/me/.codex
added: /Users/me/Library/Application Support/Cursor
...
$ mdskip check ~/Code/app
excluded by /Users/me/Code: /Users/me/Code/app
```

No `sudo` is needed. The list is per user, the same one System Settings shows.

## Install

From source, with Swift 6 (Xcode or the Command Line Tools):

```sh
curl -fsSL https://raw.githubusercontent.com/cashwu/mdskip/main/install.sh | sh
```

The script builds a release binary and copies it to `~/.local/bin`.
Set `INSTALL_DIR` to put it somewhere else.

Or build it yourself:

```sh
git clone https://github.com/cashwu/mdskip.git
cd mdskip
swift build -c release
cp .build/release/mdskip ~/.local/bin/
```

## Usage

```text
mdskip list                  Print every excluded folder
mdskip add <folder>...       Exclude folders
mdskip remove <folder>...    Stop excluding folders
mdskip check <folder>...     Show whether folders are excluded
mdskip presets               Show the presets and their folders on this Mac
mdskip preset <name>...      Exclude the folders of a preset that exist

-n, --dry-run   With add, remove or preset: show what would change
```

- Paths can be relative or start with `~`.
  `mdskip` stores the real path, so `/tmp/x` becomes `/private/tmp/x`.
- `add` skips a folder that an entry already covers,
  for example `~/Code/app` when `~/Code` is excluded.
- `remove` also works for a folder that has been deleted but is still in the list.
- `add` refuses a path whose last part is a symbolic link,
  because Spotlight would exclude the link's target instead.

### Presets

Run `mdskip presets` to see which folders of each preset exist on your Mac
and which are already excluded. `mdskip preset` adds only the folders that exist.

| Preset | Folders |
| ------ | ------- |
| `ai` | `~/.claude`, `~/.codex`, `~/.gemini`, `~/.copilot`, `~/.cursor`, `~/.grok`, `~/.kiro`, `~/.windsurf`, `~/.local/share/opencode`, and `~/Library/Application Support/` of Claude, Codex, Cursor, Antigravity, Windsurf and Kiro |
| `toolchains` | `~/.cargo`, `~/.rustup`, `~/.gradle`, `~/.m2`, `~/.npm`, `~/.pnpm-store`, `~/Library/pnpm`, `~/.bun`, `~/.deno`, `~/.nvm`, `~/.pyenv`, `~/.rbenv`, `~/.local/share/mise`, `~/go/pkg`, `~/.cache`, Xcode `DerivedData` |
| `vm` | `~/.orbstack`, `~/.colima`, `~/.lima`, the Docker Desktop and UTM containers, `~/Library/Application Support/Kiri` |

### Exit status

| Status | Meaning |
| ------ | ------- |
| 0 | Success, including no change |
| 1 | A folder could not be added or removed |
| 2 | `check` found a folder that Spotlight indexes |
| 3 | This version of macOS does not provide the functions |
| 64 | Invalid arguments |

## What to exclude

The Search Privacy list holds folders, not patterns,
so it cannot exclude every `node_modules` or `target` folder by name.
To skip build output, exclude the folder that holds your repositories.
Spotlight, Finder search and `mdfind` will then find nothing inside it,
so do this only if you search your code some other way.

Some things worth knowing before you exclude a lot:

- **Excluding a folder does not reduce writes to your SSD.**
  The tools still write the same files. What you save is the work of
  `mdworker` re-indexing them: processor time and battery.
- **Measure before you guess.** On one Mac, ten minutes of normal development
  wrote 17.5 GB. Coding agents' folders were under 0.2% of that;
  most of it was compilers and a virtual machine disk image.
  `sudo fs_usage -w -f diskio` shows real disk writes with their paths.
- **Hidden folders cost less to index than visible ones.**
  Excluding them mainly removes their entries from search results.
  Visible folders full of dependencies, such as a repositories folder, save the most.
- **Spotlight's settings switches do not stop indexing.**
  Turning off every category in System Settings only hides results.
  `mdutil -s /` shows whether the volume is still indexed.
- **Search tools with their own index need their own exclusions.**
  Launchers that crawl files themselves do not read this list.

## How it works

`mdskip` calls `_MDCopyExclusionList` and `_MDSetExclusion` in CoreServices,
the private functions System Settings uses.
Apple does not document them, so `mdskip` looks them up at run time
and exits with status 3 if they are missing.
After every change it reads the list back, and it fails if the change
is not there or if any other entry disappeared.

The tests use an in-memory store and never touch your real list:

```sh
swift test
```

## License

MIT
