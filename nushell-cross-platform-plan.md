# Nushell config: cross-platform plan

Dec 16, 2026 @Brent

## Goal and approach

The goal is one `~/.config/nushell` that starts without errors on Windows, macOS and Linux, with machine-specific values kept out of the shared files. You write the code; this plan lists what to change, in order, with file:line.

Two facts drive the order of the steps:

- `use` and `source` run at parse time, before any `if`. A runtime `if` cannot skip a file that does not exist on another OS. Pick the file in a `const` instead (tested on nu 0.117).
- `$nu.os-info.name` returns `windows`, `macos` or `linux`, and it works inside `const`. `sys host` only works at runtime, so it cannot choose a file to load.

**Platform flags.** Define them once in a `modules/platform` module and `use` it from `env.nu` and `config.nu`. A `const` in one file is not visible in another.

```nu
export const is_windows = $nu.os-info.name == "windows"
export const is_mac     = $nu.os-info.name == "macos"
export const is_linux   = $nu.os-info.name == "linux"
```

**Machine-specific values.** Values that belong to one machine (drive letters, hostnames, the JIRA paths) go in a git-ignored `local.nu`. How it loads is open: `source` fails to parse when the file is missing, so either use an autoload folder (`$nu.user-autoload-dirs`) or create an empty file on every machine. Check which works for you, and whether the nushell folder is a repo, before Step 2.

Open question: does `env.nu` run before `use modules/...` can resolve? `env.nu` is parsed first, so `modules/platform` must be reachable through `NU_LIB_DIRS`, or `env.nu` repeats the three `const` lines. Test this before Step 1.

## Step 1: Startup breakers

These stop the shell from starting, or error on every start, on a machine that is not this Windows PC. Fix them first, in this order, and run `nu` after each one.

| # | Where | Problem | Change |
| --- | --- | --- | --- |
| 1 | config.nu:135 | `source completions\git-completions.nu` uses a backslash, a parse error on macOS and Linux | Use `/` |
| 2 | config.nu:134 | `source .zoxide.nu` fails to parse when the generated file is missing | Generate it into `$nu.data-dir/vendor/autoload` so each machine creates its own, and delete the `source` line |
| 3 | config.nu:1 | `$env.TERM` errors when `TERM` is unset (Windows terminals other than Ghostty) | `$env.TERM? == "xterm-ghostty"` |
| 4 | config.nu:302 | `oh-my-posh` reads `$env.USERPROFILE` with backslashes; errors if it is not installed | `$nu.home-dir \| path join .config oh-my-posh.toml`, guarded by `which oh-my-posh` |
| 5 | env.nu:130-131 | `$env.XDG_CONFIG_HOME` is unset by default on Windows and macOS | `$nu.home-dir \| path join .config` |
| 6 | env.nu:134 | `which waku \| first` \| get path errors when waku is not installed | Wrap the assignment in an if, with the condition `which waku \| is-not-empty` |

`use modules/windows` and `use modules/msvs` are not on this list. Tested on the Mac: both load with no output, because their Windows calls (`wmic`, `registry query`, `sigcheck`) only run when a command is called. Keep the `use` lines and guard inside the commands instead:

```nu
# in the module file, once
const is_windows = $nu.os-info.name == "windows"

export def "open in visual-studio" [file: path] {
  if not $is_windows { error make {msg: "Windows only"} }
  # ...
}
```

A top-level `if` around the module does not work: a module file may hold only definitions, so nu 0.117 rejects it with `Expected keyword`. A guard inside a command body does work (tested). If a module ever fails to load on another OS, a `const` that picks the file (`const m = if $is_windows { "modules/windows" } else { "modules/stub" }`, then `use $m`) is the fallback; `use $const_path` works on nu 0.117.

Not in the modules list but affected: `ghostty.nu` is loaded only when `TERM` is `xterm-ghostty`, so it needs no guard once row 5 is fixed.

## Step 2: env.nu variables and paths

The shell now starts everywhere. This step removes the Windows-only and machine-only values from the shared part of `env.nu`. Build every path from `$nu.home-dir`, never from `$env.USERPROFILE`, `~` inside a string, or a literal `C:\Users\bwilliams`.

| Line | Variable or call | Problem | Change |
| --- | --- | --- | --- |
| 90 | `path add ($env.PATH \| path join '~/.local/bin')` | Tested: `$env.PATH \| path join 'X'` returns `<first PATH entry>\X`, and `~` is not expanded, so this adds a wrong directory | `path add ($nu.home-dir \| path join .local bin)` |
| 92-100 | hostname `commsys-PC58` block | Correct as a machine check, but all paths inside are Windows | Move to `local.nu`; keep as is on the work PC |
| 93-99, 104-105 | `path add ($env.PATH \| path join <absolute path>)` | Works only because an absolute second argument replaces the first | Pass the path to `path add` directly |
| 102-106 | `if (sys host \| $in.name == "Windows")` | Works, but `sys host` is a runtime query | `if $is_windows`; move `D:/WinGet/uv` to `local.nu` |
| 109-110 | `BAT_CONFIG_PATH`, `YAZI_CONFIG_HOME` | A literal `~` inside a string is passed on unexpanded | `$nu.home-dir \| path join .config bat` and `... yazi` |
| 111-112, 133 | `TELEVISION_CONFIG`, `WAKU_CONFIG_HOME`, `REX_CONFIG` | `$env.USERPROFILE` exists only on Windows; backslashes | `$nu.home-dir \| path join .config ...` |
| 114-115 | `D:\personal\github\waku-ports\` check | Drive letter | Move to `local.nu` |
| 118 | `GOPATH` | Hardcoded user directory; the default is `~/go` | Delete |
| 119 | `PNPM_HOME` | Hardcoded; the real location differs by OS | `if $is_windows` `%LOCALAPPDATA%\pnpm`, `if $is_mac` `~/Library/pnpm`, Linux `~/.local/share/pnpm` |
| 121 | `YAZI_FILE_ONE` | Git for Windows’ `file.exe` | Windows only; elsewhere `file` is already on PATH |
| 124 | `WEZTERM_LOG` | Debug setting, not an environment need | Keep or remove; no OS issue |
| 128-129 | `JIRA_CASE_DIR`, `JIRA_ATTACHMENTS_DIR` | D: and G: drives | Move to `local.nu` |
| 130-131 | `TOPIARY_*` | Depends on `XDG_CONFIG_HOME` | Fixed in Step 1 row 5 |
| 132 | `JAVA_HOME` | `C:/Program Files/Java/jdk-24` | Move to `local.nu` |
| 134 | `WAKU_QML_MODULES` | Errors when waku is missing | Fixed in Step 1 row 6 |

Two things to keep as they are: `ENV_CONVERSIONS` (lines 56-65) already lists both `PATH` and `Path`, and `char esep` is OS-aware. The prompt (lines 20-54) uses `char path_sep`, which is also correct.

The TODO at line 108 asks about setting these through the system environment instead. For the Windows-only values that is the better home, because GUI programs (Visual Studio, Rex) do not read `env.nu`.

## Step 3: config.nu functions

These functions parse everywhere but fail when called on another OS, or when a program or variable is missing.

| Line | Function | Problem | Change |
| --- | --- | --- | --- |
| 246-252 | `refreshenv` | `registry query` exists only on Windows; `$env.path` is lowercase and fails on Unix | Define it only `if $is_windows` (`const` flag cannot gate a `def`, so wrap the body in `if` and error with a clear message elsewhere) |
| 294-299 | `empty trash` | Hardcodes `C:\$Recycle.Bin` and your user’s SID | Windows: look the SID up at runtime; macOS: `~/.Trash`; Linux: `~/.local/share/Trash` |
| 176-183 | `edit-vars` | Guarded, but with `sys host` | Use `$is_windows` |
| 282-286 | `date julian` | `clip` is the Windows clipboard command | `pbcopy` on macOS, `wl-copy` or `xclip` on Linux; check whether `modules/clips` already wraps this |
| 255-261 | `count tags` | `wc -l` is not portable; `return` inside the `for` ends after the first pattern | `rg -o $pat \| lines \| length`; collect results instead of returning inside the loop |
| 185-232 | `logs copy` | Declares its own `const JIRA_ATTACHMENTS_DIR` with a G: path that duplicates the env var; `$env.JIRA_CASE_DIR == null` errors when the variable is unset | Read `$env.JIRA_ATTACHMENTS_DIR?` and `$env.JIRA_CASE_DIR?` |
| 157-174 | aliases `vim`, `nv`, `y` | `neovide` and `yazi` may be missing; no error until they are called | Acceptable; optionally define them only when `which` finds them |

The `def` limitation in row 1 is a real constraint: `def` is parse-time too, so you cannot define a command conditionally. Keep the command everywhere and make its body return a clear error when the OS is wrong.

## Step 4: modules

Each module is either portable, Windows-only, or work-only. Windows-only and work-only modules stay loaded everywhere; each command in them guards itself (Step 1). Not reviewed: `completions/git-completions.nu`, `themes/`, `menus/`; grep them for backslashes and drive letters.

| Module | Verdict | Findings (file:line) | Action |
| --- | --- | --- | --- |
| log, utils, expand, process | Portable | No OS-specific calls or paths | None |
| jira | Portable | Reads `JIRA_BASE_URL`, `JIRA_USER`, `JIRA_TOKEN` with `?` defaults (jira/mod.nu:39-41), so nothing breaks when unset | None; keep the token out of any synced file |
| windows | Windows only | `ProgramFiles(x86)` and vswhere (windows/mod.nu:5), `devenv.exe` (11), `sigcheck` (19), `procdump` (32), `wmic` (36) | Guard each command; replace `wmic` with `sys disks`, which is cross-platform and avoids a tool recent Windows 11 builds no longer ship (verify on the work PC) |
| msvs | Windows only | `$env.Path` (msvs/mod.nu:5), vswhere (9), `registry query` (31, 33), backslash replacement for clangd paths (189-194) | Guard `find_msvs` and the other commands |
| phpv (+ phpv/utils, phpv/log) | Windows only | `registry query` and `reg add` (utils/mod.nu:36-49), registry PATH merge and `$env.path` (utils/mod.nu:74-78, a copy of `refreshenv`), backslash paths `(cfg-path)\phpmanager.nuon` (mod.nu:38, 60, 108), `C:\PHPVersions` example (mod.nu:48) | Guard each command; remove the duplicate `refreshenv` by moving one copy into a shared Windows module |
| clips | Work only | `D:\commsys\clips` paths (clips/mod.nu:3, 7, 13, 19), backslash joins (37, 43, 45, 47), `cake.bat` (50) | Guard `start`; make the root a `local.nu` value instead of a `const` |
| db | Work only | `dbmanager` (db/mod.nu:7, 20), `pwsh -c New-ClipsPatch.ps1` (33) | Guard `update` and `patch`; `pwsh` is installable elsewhere, but `dbmanager` is not |
| docs | Work only | `C:\Program Files\Microsoft Office\Office16\WINWORD.EXE` (docs/mod.nu:28) | Guard `edit`, or open the file with the OS default: `start` on Windows, `open` on macOS, `xdg-open` on Linux |

`ghostty.nu` is portable; line 53 reads `$env.XDG_DATA_DIRS`, which Ghostty sets, so check that line only if you ever load the file outside Ghostty.

## Step 5: Leftovers

- config.nu:35 holds a stray `($nu.data-dir | path join 'completions')` outside any comment. It is a left-over from the commented `NU_LIB_DIRS` block above it and has no effect. Delete it; `env.nu:71-75` already sets `NU_LIB_DIRS`.
- config.nu:6-24 and env.nu:1-18 are the generated header comments for nu 0.103.0. You run 0.117; the comments are safe to remove or update.

## Verification

I can review your push, but only you can run these on each OS.

- [ ] Commit after each step, on a feature branch, so one bad step is easy to revert.
- [ ] Windows work PC: `nu` starts with no output; `which waku` check, `msvs`, `windows win`, `clips`, `db` still work; `$env.PATH` has the `commsys-PC58` entries exactly once.
- [ ] Windows home PC: same as above, with no `commsys-PC58` entries and `local.nu` absent.
- [ ] macOS: `nu` starts with no output; `echo $env.PATH` contains `~/.local/bin` expanded; `windows win ...` fails with an unknown-command error, not a parse error.
- [ ] Linux: a clean start in a container is enough: `docker run -it ghcr.io/nushell/nushell` with the config mounted.
- [ ] On each OS, run `nu --commands 'print $nu.os-info.name'` and confirm it matches the flag you branch on.
- [ ] Search both files for `bwilliams`, `C:\`, `D:\`, `G:\`, `USERPROFILE`, `LOCALAPPDATA` and confirm every hit is in `local.nu`, a Windows-only module, or a comment.

What I did not check: any of this on macOS or Linux, and whether `env.nu` can `use` a module before `config.nu` runs (open question under Goal and approach).

## Review of Step 1 changes (2026-12-16, second pass)

Reviewed `git diff 26d03fc..HEAD` on `main` (HEAD `2892d13`, same as `origin/main`). Findings only, most important first. "Tested" means run on nu 0.117 on Windows (`DESKTOP-WILLIAMS`) with the real config in a sandboxed data dir; the config starts with no errors there. Nothing was run on macOS or Linux. `local.nu` is git-ignored and not present on this machine, so I could not check it.

### Fixed since the first pass

- `modules/platform/mod.nu`: `is_windows`, `is_mac` and `is_linux` now have their own names. Tested: `$platform.is_windows` is `true` on Windows, so the Windows block at env.nu:83-87 runs (`HOME` and `JAVA_HOME` are set).
- env.nu:93-94: `TOPIARY_*` now use `.config` (tested: `C:\Users\bwilliams\.config\topiary\languages.ncl`).
- env.nu:80 `source $local` is no longer indented. `computer_name` was removed from the platform module; nothing referenced it.

### Bugs still open

1. **config.nu:124, 128**: `def edit-vars` and `def --env refreshenv` are still inside `if ($platform.is_windows) { ... }`. A `def` inside a block is scoped to that block. Tested again: after startup, `scope commands` lists `count tags` and `date julian` but not `edit-vars` or `refreshenv`. Define them at top level and put the OS guard inside the bodies, as the plan says.
2. **env.nu:55**: `$nu.home-dir | path join "modules"` is `~/modules`, not the modules folder in the config. Use `$nu.default-config-dir`. Nothing depends on it yet because config.nu:3-12 still has `use modules/...`.
3. **env.nu:4**: `$nu.home-path` does not exist in 0.117 (`$nu.home-dir`). `do -i` hides the error, so the prompt shows the full path instead of `~`.

### Removed without a replacement in the repo

Compared with `26d03fc`. If these moved into `local.nu`, ignore this; I could not see it.

4. **config.nu**: the Ghostty block and `ghostty.nu` (deleted), `use themes/everforest.nu` and `$env.config.color_config`, and the commands `y`, `usevim`, `logs copy`, `glog`, `ternary closure`, `ternary boolean`, `svn-stat`, `empty trash`. All are recoverable from `26d03fc`.
5. **env.nu**: `BAT_CONFIG_PATH`, `YAZI_CONFIG_HOME`, `YAZI_FILE_ONE`, `WAKU_CONFIG_HOME`, `PNPM_HOME`, `BAT_PAGER`, `WEZTERM_LOG`, `SQL_EDITOR`, `DOTNET_UPGRADEASSISTANT_TELEMETRY_OPTOUT`, `JIRA_CASE_DIR`, `JIRA_ATTACHMENTS_DIR`, and the `commsys-PC58` PATH block. On Windows, the `bat` and `yazi` ones are what point those tools at `~/.config`; the plan said to rebuild them from `$nu.home-dir`, not delete them. (`GOPATH` was re-added at env.nu:92; `~/go` is also the Go default, so it is redundant but harmless.)

### Still open from the plan

6. **env.nu:85**: `path add ($env.PATH | path join $'...')` still has the `path join` wrapper. It works only because the path is absolute (Step 2 row 93-99).
7. **config.nu:21**: the stray `($nu.data-dir | path join 'completions')` is still there (Step 5), with the comment fragments at 22-26.
8. **config.nu:138-150**: `count tags` (`return` inside the loop, `wc -l`) and `date julian` (`clip`) are unchanged (Step 3).
9. **`.zoxide.nu`** is still in the repo and nothing sources it. Delete it.
10. **env.nu:60**: `NU_PLUGIN_DIRS` is still `$env.` and restates the default, so it can go (optional).
11. **env.nu:106**: leftover `# source ()` comment (style only).

### Checked and correct

- config.nu:19 `source completions/git-completions.nu` (slash fixed).
- config.nu:116-121 zoxide generation, config.nu:152-154 `oh-my-posh` guard, env.nu:98-100 `waku` guard, env.nu:71 `~/.local/bin`.
- env.nu:72-80 `local.nu` / `local.default.nu` pattern with its comment, and `.gitignore` has `local.nu`.
