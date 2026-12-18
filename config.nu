# Custom Modules
use modules/platform
use modules/log
use modules/utils [ from-rgb to-rgb ]
use windows
use expand
use phpv

# Alias VIM
alias core-vim = vim
alias vim = nvim

# Alias LEAF (dipxsy leaf can't edit text, so offer $EDITOR after quitting the reader)
alias core-leaf = leaf

# Reads one file in leaf, then offers to edit it and reopens with the changes.
# Written with recursion and no try block: loop + try left nvim frozen in Rex.
def lr-session [target: path] {
  core-leaf $target
  let choice = (["Edit" "Done"] | input list "After reading:")
  if $choice == "Edit" {
    ^$env.EDITOR $target
    lr-session $target
  }
}

# Anything that isn't a single existing file (subcommands, flags, urls, no args)
# passes straight through to leaf.
def --wrapped lr [...args: string] {
  let target = if ($args | length) == 1 { $args | first | path expand } else { null }
  if $target == null or not ($target | path exists) or ($target | path type) != "file" {
    core-leaf ...$args
  } else {
    lr-session $target
  }
}

alias leaf = lr

source completions/git-completions.nu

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

# TODO: Move to module, also default path here so it can be called from anywhere
def "count tags" [patterns: list<string>] {
  $patterns | each {|pat|
    { pattern: $pat found: (rg -o $pat | lines | length) }
  }
}

if (which oh-my-posh | is-not-empty) {
  oh-my-posh init nu --strict --config ($nu.home-dir | path join .config oh-my-posh.toml)
}
