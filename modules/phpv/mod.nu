use ../log
use ../windows
use ../platform

const default = {
  Root: ""
  Targets: {}
  Current: ""
}

def test-path [path: string] {
  if ($path | path exists) { true } else { false }
}

def cfg-path [] {
  ($nu.default-config-dir | path join phpmanager)
}

def cfg-file [] {
  ($nu.default-config-dir | path join phpmanager phpmanager.nuon)
}

def try-open-cfg []: nothing -> record<ok: bool, data: record> {
  try {
    let file = open $'(cfg-file)'
    {ok: true data: $file}
  } catch {
    $default | to nuon --indent 2 | save -f (cfg-path | path join phpmanager.nuon)
    {ok: false data: $default}
  }
}

# PHP Nushell Module for managing multiple versions PHP
# 
# Subcommands: init, add, set, list
export def main [] {
  if ($platform.is_windows) {
    let res = try-open-cfg
    if not $res.ok {
      log -p info "phpv has not been setup. Run `phpv init`"
      return
    }

    if $res.data.Current == "" {
      log -p warn "`phpv set` has not been run."
      return
    }

    log $"Running PHP: ($res.data.Current)"
  } else {
    error make { msg: "Windows only" }
  }
}

# Initializes `phpv` by setting your `Root`
# which is where the version of PHP will be linked to and the `Root`
# will be added to your path when you run `phpv set` after adding
# at least one version
export def init [
  root: string # A directory where you want your PHP version to be sourced from
] {
  if ($platform.is_windows) {
    if not (test-path (cfg-path)) {
      mkdir (cfg-path)
    }

    let res = try-open-cfg

    try {
      let out = $res.data | upsert $.Root ($root | path split | path join)
      $out | to nuon --indent 2 | save -f (cfg-path | path join phpmanager.nuon)
    } catch {|err|
      log -e $err ""
    }
  } else {
    error make { msg: "Windows only" }
  }
}

# Adds the version to list of valid targets for PHP
# version setting
export def add [
  version: string # Version number to add Ex: 8.3
  path: string    # Path to the PHP install Ex: C:\PHPVersions\8.3.36\
] {
  if ($platform.is_windows) {
    let cell_path = [Targets $version] | into cell-path
    let res = try-open-cfg

    if ($res.data | get Root) == "" {
      log --prefix error "Root is missing please run `phpv init`"
      return
    }

    try {
      let out = $res.data | upsert $cell_path ($path | path split | path join)
      $out | to nuon --indent 2 | save -f (cfg-path | path join phpmanager.nuon)
    } catch {|err|
      log -e $err ""
    }
  } else {
    error make { msg: "Windows only" }
  }
}

# Lists out the `phpv` config
export def list [] {
  if ($platform.is_windows) {
    let res = try-open-cfg

    if not $res.ok {
      log -p error "`phpv` configuration file not found. Please run `phpv init`"
      return
    }

    let cfg = $res.data

    {
      root: $cfg.Root
      current: $cfg.Current
      targets: ($cfg.Targets | transpose name dir | insert active {|t| $t.name == $cfg.Current })
    } | table --expand
  } else {
    error make { msg: "Windows only" }
  }
}

# Sets the active PHP version by creating a junction between
# the version you specified and the root you have set
# if `Root` is not in your path after this command is ran
# the first time, it will be added
export def --env set [
  version: string # PHP Version to switch to
] {
  if ($platform.is_windows) {
    let res = try-open-cfg

    if not $res.ok {
      log -p info "phpv has not been setup. Run `phpv init`"
      return
    }

    try {
      let root = $res.data | get Root
      let target = $res.data | get Targets | get $version

      # Create a junction of the folder back into our Root
      windows junction-set $root $target
      # Add our $root to the users PATH if it wasn't already there
      windows add-to-path $root

      let out = $res.data | upsert $.Current $version
      $out | to nuon --indent 2 | save -f (cfg-path | path join phpmanager.nuon)
    } catch {|err|
      log -e $err ""
    }

    windows refreshenv
  } else {
    error make { msg: "Windows only" }
  }
}
