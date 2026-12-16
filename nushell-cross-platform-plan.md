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

**Machine-specific values.** Values that belong to one machine (drive letters, hostnames, the JIRA paths) go in a git-ignored `local.nu`, loaded the same way as the stub files in Step 1. Whether it is git-ignored depends on whether the nushell folder is a repo; check that first.

Open question: does `env.nu` run before `use modules/...` can resolve? `env.nu` is parsed first, so `modules/platform` must be reachable through `NU_LIB_DIRS`, or `env.nu` repeats the three `const` lines. Test this before Step 1.

## Step 1: Startup breakers

These stop the shell from starting, or error on every start, on a machine that is not this Windows PC. Fix them first, in this order, and run `nu` after each one.

| # | Where | Problem | Change |
| --- | --- | --- | --- |
| 1 | config.nu:135 | `source completions\git-completions.nu` uses a backslash, a parse error on macOS and Linux | Use `/` |
| 2 | config.nu:145 | `use modules/windows` loads on every OS; the module calls Windows tools (`wmic`, `sigcheck`, vswhere) | Choose the file in a `const`, with an empty stub module for non-Windows |
| 3 | config.nu:143 | `use modules/msvs` is Windows only: `registry query`, `$env.Path`, `ProgramFiles(x86)` | Same `const` + stub pattern as row 2 |
| 4 | config.nu:134 | `source .zoxide.nu` fails to parse when the generated file is missing | Generate it into `$nu.data-dir/vendor/autoload` so each machine creates its own, and delete the `source` line |
| 5 | config.nu:1 | `$env.TERM` errors when `TERM` is unset (Windows terminals other than Ghostty) | `$env.TERM? == "xterm-ghostty"` |
| 6 | config.nu:302 | `oh-my-posh` reads `$env.USERPROFILE` with backslashes; errors if it is not installed | `$nu.home-path \| path join .config oh-my-posh.toml`, guarded by `which oh-my-posh` |
| 7 | env.nu:130-131 | `$env.XDG_CONFIG_HOME` is unset by default on Windows and macOS | `$env.XDG_CONFIG_HOME? \| default ($nu.home-path \| path join .config)` |
| 8 | env.nu:134 | `which waku \| first` errors when waku is not installed | Guard with `which waku \| is-not-empty` |

The stub pattern for rows 2 and 3, to model on:

```nu
const windows_module = if $is_windows { "modules/windows" } else { "modules/stub" }
use $windows_module
```

The stub is a `mod.nu` that exports nothing. Tested on nu 0.117: `use $const_path` works, and the module is named after its folder, so the real module’s commands stay under their own name and the stub adds none. On macOS a call to `windows win ...` then fails as an unknown command, which is the expected result.

Not in the modules list but affected: `ghostty.nu` is loaded only when `TERM` is `xterm-ghostty`, so it needs no guard once row 5 is fixed.

## Step 2: env.nu variables and paths

The shell now starts everywhere. This step removes the Windows-only and machine-only values from the shared part of `env.nu`. Build every path from `$nu.home-path`, never from `$env.USERPROFILE`, `~` inside a string, or a literal `C:\Users\bwilliams`.

| Line | Variable or call | Problem | Change |
| --- | --- | --- | --- |
| 90 | `path add ($env.PATH \| path join '~/.local/bin')` | Tested: `$env.PATH \| path join 'X'` returns `<first PATH entry>\X`, and `~` is not expanded, so this adds a wrong directory | `path add ($nu.home-path \| path join .local bin)` |
| 92-100 | hostname `commsys-PC58` block | Correct as a machine check, but all paths inside are Windows | Move to `local.nu`; keep as is on the work PC |
| 93-99, 104-105 | `path add ($env.PATH \| path join <absolute path>)` | Works only because an absolute second argument replaces the first | Pass the path to `path add` directly |
| 102-106 | `if (sys host \| $in.name == "Windows")` | Works, but `sys host` is a runtime query | `if $is_windows`; move `D:/WinGet/uv` to `local.nu` |
| 109-110 | `BAT_CONFIG_PATH`, `YAZI_CONFIG_HOME` | A literal `~` inside a string is passed on unexpanded | `$nu.home-path \| path join .config bat` and `... yazi` |
| 111-112, 133 | `TELEVISION_CONFIG`, `WAKU_CONFIG_HOME`, `REX_CONFIG` | `$env.USERPROFILE` exists only on Windows; backslashes | `$nu.home-path \| path join .config ...` |
| 114-115 | `D:\personal\github\waku-ports\` check | Drive letter | Move to `local.nu` |
| 118 | `GOPATH` | Hardcoded user directory; the default is `~/go` | Delete |
| 119 | `PNPM_HOME` | Hardcoded; the real location differs by OS | `if $is_windows` `%LOCALAPPDATA%\pnpm`, `if $is_mac` `~/Library/pnpm`, Linux `~/.local/share/pnpm` |
| 121 | `YAZI_FILE_ONE` | Git for Windows’ `file.exe` | Windows only; elsewhere `file` is already on PATH |
| 124 | `WEZTERM_LOG` | Debug setting, not an environment need | Keep or remove; no OS issue |
| 128-129 | `JIRA_CASE_DIR`, `JIRA_ATTACHMENTS_DIR` | D: and G: drives | Move to `local.nu` |
| 130-131 | `TOPIARY_*` | Depends on `XDG_CONFIG_HOME` | Fixed in Step 1 row 7 |
| 132 | `JAVA_HOME` | `C:/Program Files/Java/jdk-24` | Move to `local.nu` |
| 134 | `WAKU_QML_MODULES` | Errors when waku is missing | Fixed in Step 1 row 8 |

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

Each module is either portable, Windows-only, or work-only. Windows-only and work-only modules get the stub pattern from Step 1 instead of editing their insides. Not reviewed: `completions/git-completions.nu`, `themes/`, `menus/`; grep them for backslashes and drive letters.

| Module | Verdict | Findings (file:line) | Action |
| --- | --- | --- | --- |
| log, utils, expand, process | Portable | No OS-specific calls or paths | None |
| jira | Portable | Reads `JIRA_BASE_URL`, `JIRA_USER`, `JIRA_TOKEN` with `?` defaults (jira/mod.nu:39-41), so nothing breaks when unset | None; keep the token out of any synced file |
| windows | Windows only | `ProgramFiles(x86)` and vswhere (windows/mod.nu:5), `devenv.exe` (11), `sigcheck` (19), `procdump` (32), `wmic` (36) | Stub on other OSes; replace `wmic` with `sys disks`, which is cross-platform and avoids a tool recent Windows 11 builds no longer ship (verify on the work PC) |
| msvs | Windows only | `$env.Path` (msvs/mod.nu:5), vswhere (9), `registry query` (31, 33), backslash replacement for clangd paths (189-194) | Stub on other OSes |
| phpv (+ phpv/utils, phpv/log) | Windows only | `registry query` and `reg add` (utils/mod.nu:36-49), registry PATH merge and `$env.path` (utils/mod.nu:74-78, a copy of `refreshenv`), backslash paths `(cfg-path)\phpmanager.nuon` (mod.nu:38, 60, 108), `C:\PHPVersions` example (mod.nu:48) | Stub on other OSes; remove the duplicate `refreshenv` by moving one copy into a shared Windows module |
| clips | Work only | `D:\commsys\clips` paths (clips/mod.nu:3, 7, 13, 19), backslash joins (37, 43, 45, 47), `cake.bat` (50) | Stub on other machines; make the root a `local.nu` value instead of a `const` |
| db | Work only | `dbmanager` (db/mod.nu:7, 20), `pwsh -c New-ClipsPatch.ps1` (33) | Stub on other machines; `pwsh` is installable elsewhere, but `dbmanager` is not |
| docs | Work only | `C:\Program Files\Microsoft Office\Office16\WINWORD.EXE` (docs/mod.nu:28) | Stub, or open the file with the OS default: `start` on Windows, `open` on macOS, `xdg-open` on Linux |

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
