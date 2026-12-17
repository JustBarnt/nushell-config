# Nushell config: cross-platform plan

Dec 16, 2026 @Brent

Status as of HEAD `50d9383`. Line numbers are the current ones in that commit. Done means you changed it and I read the result; "tested" means I ran it on nu 0.117 on Windows. Nothing was run on macOS or Linux, and `local.nu` is git-ignored and not on this machine.

## Goal and approach

The goal is one `~/.config/nushell` that starts without errors on Windows, macOS and Linux, with machine-specific values kept out of the shared files. You write the code; this plan lists what to change, in order, with file:line.

Two facts drive the order of the steps:

- `use` and `source` run at parse time, before any `if`. A runtime `if` cannot skip a file that does not exist on another OS. Pick the file in a `const` instead (tested on nu 0.117).
- `$nu.os-info.name` returns `windows`, `macos` or `linux`, and it works inside `const`. `sys host` only works at runtime, so it cannot choose a file to load.

**Platform flags (done).** `modules/platform/mod.nu` exports `is_windows`, `is_mac` and `is_linux`; `env.nu:1` and `config.nu:2` have `use modules/platform`, so you write `$platform.is_windows`. Tested: `true` on Windows. To write the bare `$is_windows`, import the names: `use modules/platform [is_windows]`.

**Machine-specific values (done).** `env.nu:72-80` picks `local.nu` when it exists and the committed empty `local.default.nu` otherwise, then runs `source $local`. `.gitignore` has `local.nu`. A runtime `if` or `try` around `source` does not work, because the file is resolved at parse time.

**Open question (answered).** `env.nu` can `use modules/platform`: the relative path resolves, and it works today. A bare `use platform` needs the lib dirs as a `const` (`env.nu:52`, already a const) with the config's `modules` folder in it. `env.nu:55` has the wrong path, see Step 2.

## Step 1: Startup breakers (done)

| # | Now | What | Status |
| --- | --- | --- | --- |
| 1 | config.nu:19 | `source completions/git-completions.nu` uses a slash | Done |
| 2 | config.nu:117-121 | zoxide script generated into `$nu.vendor-autoload-dirs \| last`, guarded by `which zoxide`; the `source .zoxide.nu` line and `.zoxide.nu` are deleted | Done |
| 3 | (removed) | the `$env.TERM == "xterm-ghostty"` block and `ghostty.nu` are gone | Removed, see Step 5 |
| 4 | config.nu:158-160 | `oh-my-posh` guarded by `which`, config path from `$nu.home-dir` | Done |
| 5 | env.nu:94-95 | `TOPIARY_*` built from `$nu.home-dir \| path join .config ...` | Done |
| 6 | env.nu:99-101 | `WAKU_QML_MODULES` assigned only when `which waku` finds it | Done |

`use modules/windows` and `use modules/msvs` (config.nu:8, 10) are not startup breakers. Tested on the Mac: both load with no output, because their Windows calls only run when a command is called. A module file may hold only definitions, so a top-level `if` around a module fails with `Expected keyword`. Guard inside the command bodies instead (Step 4).

## Step 2: env.nu variables and paths

Build every path from `$nu.home-dir`, never from `$env.USERPROFILE`, `~` inside a string, or a literal `C:\Users\bwilliams`.

| Now | Variable or call | Status |
| --- | --- | --- |
| env.nu:70 | `~/.local/bin` is now `path add ($nu.home-dir \| path join .local bin)` | Done |
| (removed) | the `commsys-PC58` PATH block | Removed; assumed moved to `local.nu`, not visible here |
| env.nu:85 | `path add ($env.PATH \| path join <absolute path>)` still has the `path join` wrapper; it works only because the path is absolute | Open: `path add '<path>'` directly |
| env.nu:83-87 | the Windows block is now `if ($platform.is_windows)` and sets `HOME`, the Visual Studio Installer PATH entry and `JAVA_HOME` (from `$env.ProgramFiles`) | Done; tested |
| (removed) | `BAT_CONFIG_PATH`, `YAZI_CONFIG_HOME` | Open: removed, not rebuilt from `$nu.home-dir \| path join .config bat` and `... yazi`. On Windows they are what point bat and yazi at `~/.config` |
| env.nu:93, 96 | `TELEVISION_CONFIG`, `REX_CONFIG` from `$nu.home-dir` | Done |
| (removed) | `WAKU_CONFIG_HOME` and the waku-ports check | Removed; assumed moved to `local.nu` |
| env.nu:92 | `GOPATH` is `$nu.home-dir \| path join go` (the Go default, so redundant but harmless) | Done |
| (removed) | `PNPM_HOME`, `YAZI_FILE_ONE`, `WEZTERM_LOG` | Open: confirm they are in `local.nu` or the system environment. yazi on Windows needs `YAZI_FILE_ONE` |
| (removed) | `BAT_PAGER`, `SQL_EDITOR`, `DOTNET_UPGRADEASSISTANT_TELEMETRY_OPTOUT` | Open: same check |
| (removed) | `JIRA_CASE_DIR`, `JIRA_ATTACHMENTS_DIR` | Removed; assumed moved to `local.nu` |
| env.nu:94-95 | `TOPIARY_*` (Step 1 row 5) | Done |
| env.nu:99-101 | `WAKU_QML_MODULES` (Step 1 row 6) | Done |
| env.nu:55 | `$nu.home-dir \| path join "modules"` is `~/modules`, not the config's modules folder | Open: use `$nu.default-config-dir` |
| env.nu:4 | `$nu.home-path` does not exist in 0.117; `do -i` hides the error, so the prompt shows the full path instead of `~` | Open: `$nu.home-dir` |
| env.nu:60 | `NU_PLUGIN_DIRS` is still `$env.` and restates the default | Open, optional: delete |

Two things to keep as they are: `ENV_CONVERSIONS` (env.nu:39-48) lists both `PATH` and `Path`, and `char esep` is OS-aware. The prompt (env.nu:3-37) uses `char path_sep`, which is also correct.

## Step 3: config.nu functions

| Now | Function | Status |
| --- | --- | --- |
| config.nu:131-141 | `refreshenv` defined at top level, OS guard inside the body, `error make` on other OSes | Done; tested: defined after startup |
| config.nu:123-129 | `edit-vars`, same pattern | Done; tested |
| config.nu:144-150 | `count tags`: `wc -l` is not portable, and `return` inside the `for` ends after the first pattern | Open: `rg -o $pat \| lines \| length`; collect the results |
| config.nu:152-156 | `date julian`: `clip` is the Windows clipboard command | Open: `pbcopy` on macOS, `wl-copy` or `xclip` on Linux; check whether `modules/clips` already wraps this |
| (removed) | `empty trash` | Removed |
| (removed) | `logs copy` | Removed |
| config.nu:15-17 | aliases `core-vim`, `vim`, `nv`; `y` is removed | Acceptable: `neovide` may be missing, no error until called |

`def` is parse-time too, so you cannot define a command conditionally. Keep the command everywhere and make its body return a clear error when the OS is wrong, as `edit-vars` and `refreshenv` now do.

## Step 4: modules (open)

No file under `modules/` changed except the new `modules/platform`. Each module is either portable, Windows-only, or work-only. Windows-only and work-only modules stay loaded everywhere; each command in them guards itself, with `if not $platform.is_windows { error make {msg: "Windows only"} }` (or a local `const is_windows`). Not reviewed: `completions/git-completions.nu`, `themes/`, `menus/`; grep them for backslashes and drive letters.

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

## Step 5: Leftovers

| Now | What | Status |
| --- | --- | --- |
| config.nu:21 | stray `($nu.data-dir \| path join 'completions')` outside any comment, with comment fragments at config.nu:22-26 | Open: delete; `env.nu:52-56` already sets `NU_LIB_DIRS` |
| (removed) | generated 0.103.0 header comments | Done |
| env.nu:105-106 | leftover `# To load from a custom file ... # source ()` comment | Open, style only |
| (removed) | the Ghostty block and `ghostty.nu`, `use themes/everforest.nu` with `$env.config.color_config`, and the commands `y`, `usevim`, `logs copy`, `glog`, `ternary closure`, `ternary boolean`, `svn-stat`, `empty trash` | Open: confirm the removal is intended or that they live in `local.nu`; all are in `26d03fc` |

## Verification

I can review your push, but only you can run these on each OS.

- [ ] Commit after each step, on a feature branch, so one bad step is easy to revert.
- [ ] Windows work PC: `nu` starts with no output; `which waku` check, `msvs`, `windows win`, `clips`, `db` still work; `$env.PATH` has the `commsys-PC58` entries exactly once (from `local.nu`).
- [ ] Windows home PC: same as above, with no `commsys-PC58` entries and `local.nu` absent.
- [ ] macOS: `nu` starts with no output; `echo $env.PATH` contains `~/.local/bin` expanded; `windows win ...` fails with an unknown-command error, not a parse error.
- [ ] Linux: a clean start in a container is enough: `docker run -it ghcr.io/nushell/nushell` with the config mounted.
- [ ] On each OS, run `nu --commands 'print $nu.os-info.name'` and confirm it matches the flag you branch on.
- [ ] Search both files for `bwilliams`, `C:\`, `D:\`, `G:\`, `USERPROFILE`, `LOCALAPPDATA` and confirm every hit is in `local.nu`, a Windows-only module, or a comment.

What I did not check: any of this on macOS or Linux, or the contents of `local.nu`.

## Review of Step 1 changes (2026-12-16, third pass)

Reviewed `git diff 26d03fc..HEAD` on `main` (HEAD `50d9383`, same as `origin/main`). Line numbers below are the current ones in HEAD. Findings only, most important first. "Tested" means run on nu 0.117 on Windows (`DESKTOP-WILLIAMS`) with the real config in a sandboxed data dir; the config starts with no errors there. Nothing was run on macOS or Linux. `local.nu` is git-ignored and not present on this machine, so I could not check it.

### Fixed since the earlier passes

- `modules/platform/mod.nu`: `is_windows`, `is_mac` and `is_linux` have their own names. Tested: `$platform.is_windows` is `true` on Windows, so the Windows block at env.nu:83-87 runs (`HOME` and `JAVA_HOME` are set).
- config.nu:123, 131: `edit-vars` and `refreshenv` are defined at top level with the OS guard inside the body. Tested: both exist after startup.
- env.nu:94-95: `TOPIARY_*` use `.config`.
- `.zoxide.nu` is deleted. `source $local` (env.nu:80) is no longer indented.

### Bugs still open

1. **env.nu:55**: `$nu.home-dir | path join "modules"` is `~/modules`, not the modules folder in the config. Use `$nu.default-config-dir`. Nothing depends on it yet because config.nu:3-12 still has `use modules/...`.
2. **env.nu:4**: `$nu.home-path` does not exist in 0.117 (`$nu.home-dir`). `do -i` hides the error, so the prompt shows the full path instead of `~`.

### Removed without a replacement in the repo

Compared with `26d03fc`. If these moved into `local.nu`, ignore this; I could not see it.

3. **config.nu**: the Ghostty block and `ghostty.nu` (deleted), `use themes/everforest.nu` and `$env.config.color_config`, and the commands `y`, `usevim`, `logs copy`, `glog`, `ternary closure`, `ternary boolean`, `svn-stat`, `empty trash`. All are recoverable from `26d03fc`.
4. **env.nu**: `BAT_CONFIG_PATH`, `YAZI_CONFIG_HOME`, `YAZI_FILE_ONE`, `WAKU_CONFIG_HOME`, `PNPM_HOME`, `BAT_PAGER`, `WEZTERM_LOG`, `SQL_EDITOR`, `DOTNET_UPGRADEASSISTANT_TELEMETRY_OPTOUT`, `JIRA_CASE_DIR`, `JIRA_ATTACHMENTS_DIR`, and the `commsys-PC58` PATH block. On Windows, the `bat` and `yazi` ones are what point those tools at `~/.config`; the plan said to rebuild them from `$nu.home-dir`, not delete them. (`GOPATH` was re-added at env.nu:92; `~/go` is also the Go default, so it is redundant but harmless.)

### Still open from the plan

5. **env.nu:85**: `path add ($env.PATH | path join $'...')` still has the `path join` wrapper. It works only because the path is absolute (Step 2 row 93-99).
6. **config.nu:21**: the stray `($nu.data-dir | path join 'completions')` is still there (Step 5), with the comment fragments at 22-26.
7. **config.nu:144-156**: `count tags` (`return` inside the loop, `wc -l`) and `date julian` (`clip`, line 152) are unchanged (Step 3).
8. **env.nu:60**: `NU_PLUGIN_DIRS` is still `$env.` and restates the default, so it can go (optional).
9. **env.nu:106**: leftover `# source ()` comment (style only).

### Checked and correct

- config.nu:19 `source completions/git-completions.nu` (slash fixed).
- config.nu:117-121 zoxide generation, config.nu:158-160 `oh-my-posh` guard, env.nu:99-101 `waku` guard, env.nu:70 `~/.local/bin`.
- env.nu:72-80 `local.nu` / `local.default.nu` pattern with its comment, and `.gitignore` has `local.nu`.
