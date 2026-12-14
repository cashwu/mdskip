# mdskip

[English](README.md)

用指令管理 Spotlight 不建立索引的資料夾。

macOS 只能在「**系統設定 → Spotlight → 搜尋隱私**」手動排除資料夾。
`mdutil` 只能對整個磁碟區開關索引，不能排除單一資料夾。
`mdskip` 修改的是系統設定用的同一份搜尋隱私清單，所以可以寫進腳本，
也內建幾組預設清單，涵蓋開發工具和 AI 程式助理常寫入的資料夾。

```console
$ mdskip preset ai
added: /Users/me/.claude
added: /Users/me/.codex
added: /Users/me/Library/Application Support/Cursor
...
$ mdskip check ~/Code/app
excluded by /Users/me/Code: /Users/me/Code/app
```

不需要 `sudo`。這份清單是每個使用者各自一份，跟系統設定裡看到的相同。

## 安裝

從原始碼建置，需要 Swift 6（Xcode 或 Command Line Tools）：

```sh
curl -fsSL https://raw.githubusercontent.com/cashwu/mdskip/main/install.sh | sh
```

腳本會建置 release 版本並複製到 `~/.local/bin`。想放到別的地方，就設定 `INSTALL_DIR`。

也可以自己建置：

```sh
git clone https://github.com/cashwu/mdskip.git
cd mdskip
swift build -c release
cp .build/release/mdskip ~/.local/bin/
```

## 使用方式

```text
mdskip list                  列出所有被排除的資料夾
mdskip add <資料夾>...        排除資料夾
mdskip remove <資料夾>...     取消排除
mdskip check <資料夾>...      查看資料夾是否被排除
mdskip presets               列出預設清單，以及這台 Mac 上有哪些資料夾
mdskip preset <名稱>...       排除預設清單裡存在的資料夾

-n, --dry-run   搭配 add、remove、preset：只顯示會改什麼，不實際修改
```

- 路徑可以是相對路徑，也可以用 `~` 開頭。
  `mdskip` 存的是實際路徑，所以 `/tmp/x` 會變成 `/private/tmp/x`。
- 已經被上層資料夾涵蓋的路徑，`add` 會略過。例如 `~/Code` 已排除時，加 `~/Code/app` 不會重複新增。
- 資料夾已經刪除、但還留在清單裡時，`remove` 一樣能移除。
- 路徑最後一段是 symbolic link 時，`add` 會拒絕，因為 Spotlight 實際排除的會是連結指向的位置。

### 預設清單

`mdskip presets` 會列出每組清單在你的 Mac 上有哪些資料夾、哪些已經排除。
`mdskip preset` 只會加入實際存在的資料夾。

| 名稱 | 資料夾 |
| ---- | ------ |
| `ai` | `~/.claude`、`~/.codex`、`~/.gemini`、`~/.copilot`、`~/.cursor`、`~/.grok`、`~/.kiro`、`~/.windsurf`、`~/.local/share/opencode`，以及 Claude、Codex、Cursor、Antigravity、Windsurf、Kiro 在 `~/Library/Application Support/` 的資料夾 |
| `toolchains` | `~/.cargo`、`~/.rustup`、`~/.gradle`、`~/.m2`、`~/.npm`、`~/.pnpm-store`、`~/Library/pnpm`、`~/.bun`、`~/.deno`、`~/.nvm`、`~/.pyenv`、`~/.rbenv`、`~/.local/share/mise`、`~/go/pkg`、`~/.cache`、Xcode 的 `DerivedData` |
| `vm` | `~/.orbstack`、`~/.colima`、`~/.lima`、Docker Desktop 和 UTM 的 container、`~/Library/Application Support/Kiri` |

### 結束代碼

| 代碼 | 意義 |
| ---- | ---- |
| 0 | 成功，包含沒有變更 |
| 1 | 有資料夾無法新增或移除 |
| 2 | `check` 發現有資料夾仍被索引 |
| 3 | 這個版本的 macOS 沒有提供需要的函式 |
| 64 | 參數錯誤 |

## 該排除哪些資料夾

搜尋隱私清單只能放資料夾，不能放 pattern，
所以沒辦法用名稱排除所有 `node_modules` 或 `target`。
想略過編譯產物，就排除放 repo 的那個資料夾。
排除後 Spotlight、Finder 搜尋和 `mdfind` 都搜不到裡面的檔案，
所以只有在你用其他方式搜尋程式碼時才這樣做。

大量排除之前，有幾件事值得先知道：

- **排除資料夾不會減少 SSD 寫入。**
  工具照樣寫同樣的檔案，省下的是 `mdworker` 重新索引的 CPU 和電量。
- **先量再猜。** 在一台 Mac 上，十分鐘的日常開發寫入了 17.5 GB，
  AI 程式助理的資料夾不到 0.2%，大部分來自編譯器和虛擬機的磁碟映像。
  `sudo fs_usage -w -f diskio` 可以看到實際的磁碟寫入和路徑。
- **隱藏資料夾的索引成本比一般資料夾低。**
  排除它們主要是讓搜尋結果少掉這些項目。
  放滿依賴套件的一般資料夾，例如放 repo 的資料夾，排除後省最多。
- **Spotlight 設定裡的開關不會停止索引。**
  把系統設定裡的類別全部關掉，只是不顯示結果。
  用 `mdutil -s /` 可以確認磁碟區是否還在建索引。
- **有自己索引的搜尋工具要另外排除。**
  自己爬檔案的啟動器不會讀這份清單。

## 運作方式

`mdskip` 呼叫 CoreServices 裡的 `_MDCopyExclusionList` 和 `_MDSetExclusion`，
也就是系統設定使用的私有函式。
Apple 沒有公開說明這兩個函式，所以 `mdskip` 在執行時才查找，找不到就以代碼 3 結束。
每次修改後都會重新讀取清單，如果沒看到這次的變更，或有其他項目消失，就回報失敗。

測試使用記憶體中的假清單，不會動到你真正的設定：

```sh
swift test
```

## 授權

MIT
