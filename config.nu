# Custom Modules
use modules/platform
use modules/log
use modules/utils [ from-rgb to-rgb ]
use modules/clips
use modules/db
use modules/docs
use modules/msvs
use modules/expand
use modules/windows
use modules/phpv
use modules/jira *

# Alias VIM
alias core-vim = vim
alias vim = nvim
alias nv = neovide

source completions/git-completions.nu

($nu.data-dir | path join 'completions') # default home for nushell completions
# # You can replace (override) or append to this list by shadowing the constant
# const NU_LIB_DIRS = $NU_LIB_DIRS ++ [($nu.default-config-dir | path join 'modules')]

# # An environment variable version of this also exists. It is searched after the constant.
# $env.NU_LIB_DIRS ++= [ ($nu.data-dir | path join "nu_scripts") ]

$env.config.auto_cd_implicit = true
$env.config.show_banner = false
$env.config.filesize.unit = "binary"
$env.config.table = {
  mode: single #reinforced
  index_mode: auto
  show_empty: true
  padding: {left: 2 right: 2}
  trim: {
    methodology: wrapping
    wrapping_try_keep_words: true
    truncating_suffix: "..."
  }
  header_on_separator: false
  missing_value_symbol: "NULL"
  batch_duration: 5sec
}
$env.config.error_style = "fancy"
$env.config.rm.always_trash = true
$env.config.ls = {
  use_ls_colors: true
  clickable_links: true
}
$env.config.history = {
  file_format: "plaintext"
}
$env.config.completions = {
  case_sensitive: false
  quick: true
  partial: false
  algorithm: "prefix"
  external: {
    enable: true
    max_results: 100
    completer: null
  }
  use_ls_colors: true
}
$env.config.cursor_shape.vi_insert = "line"
$env.config.cursor_shape.vi_normal = "block"
$env.config.footer_mode = 50
# $env.config.float_precision = 2
$env.config.buffer_editor = "nvim"
$env.config.use_ansi_coloring = true
$env.config.bracketed_paste = true
$env.config.edit_mode = "vi"
$env.config.shell_integration = {
  osc2: true
  osc7: true
  osc8: true
  osc9_9: true
  osc133: true
  osc633: true
  reset_application_mode: true
}
$env.config.render_right_prompt_on_last_line = true
$env.config.use_kitty_protocol = true
$env.config.highlight_resolved_externals = true
$env.config.recursion_limit = 50
$env.config.plugins = {}
$env.config.plugin_gc = {
  default: {
    enabled: true
    stop_after: 10sec
  }
  plugins: {
    gstat: {
      enabled: true
    }
    query: {
      enabled: true
    }
    formats: {
      enabled: true
    }
  }
}

$env.config.hooks = {
  # pre_prompt: [{ null }] # run before the prompt is shown
  pre_execution: [{ null }] # run before the repl input is run
  env_change: {
    PWD: [{|before after| null }] # run if the PWD environment is different since the last repl input
  }
  display_output: "if (term size).columns >= 100 { table } else { table }" # run to display the output of a pipeline
  command_not_found: { null } # return an error message when a command is not found
}

# Add zoxide completions if installed
if (which zoxide | is-not-empty) {
  let dir = $nu.vendor-autoload-dirs | last
  mkdir $dir
  zoxide init nushell | save -f ($dir | path join zoxide.nu)
}

def edit-vars [] {
  if ($platform.is_windows) {
    rundll32.exe sysdm.cpl,EditEnvironmentVariables
  } else {
    error make { msg: "Windows only" }
  }
}

def --env refreshenv [] {
  if ($platform.is_windows) {
    let user_path = registry query --hkcu environment | where name == Path | get value | split row ';' | where {|x| $x != '' }
    let sys_path = registry query --hklm 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment' | where name == Path | get value | split row ';' | where {|x| $x != '' }

    let out = $user_path ++ $sys_path ++ $env.path | uniq --ignore-case
    $env.path = $out
  } else {
    error make { msg: "Windows only" }
  }
}

# TODO: Move to module, also default path here so it can be called from anywhere
def "count tags" [patterns: list<string>] {
  for pat in $patterns {
    let count = rg -o $pat | wc -l

    return {pattern: $pat found: $count}
  }
}

def "date julian" [] {
  let julian = date now | format date "%y%j"
  $julian | clip
  $julian
}

if (which oh-my-posh | is-not-empty) {
  oh-my-posh init nu --strict --config ($nu.home-dir | path join .config oh-my-posh.toml)
}
