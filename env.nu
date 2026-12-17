use modules/platform

$env.PROMPT_COMMAND = {||
  let dir = match (do -i { $env.PWD | path relative-to $nu.home-path }) {
    null => $env.PWD
    '' => '~'
    $relative_pwd => ([~ $relative_pwd] | path join)
  }

  let path_color = (if (is-admin) { ansi red_bold } else { ansi green_bold })
  let separator_color = (if (is-admin) { ansi light_red_bold } else { ansi light_green_bold })
  let path_segment = $"($path_color)($dir)(ansi reset)"

  $path_segment | str replace --all (char path_sep) $"($separator_color)(char path_sep)($path_color)"
}

$env.PROMPT_COMMAND_RIGHT = {||
  # create a right prompt in magenta with green separators and am/pm underlined
  let time_segment = (
    [
      (ansi reset)
      (ansi magenta)
      (date now | format date '%x %X') # try to respect user's locale
    ] | str join | str replace --regex --all "([/:])" $"(ansi green)${1}(ansi magenta)" | str replace --regex --all "([AP]M)" $"(ansi magenta_underline)${1}"
  )

  let last_exit_code = if ($env.LAST_EXIT_CODE != 0) {
    (
      [
        (ansi rb)
        ($env.LAST_EXIT_CODE)
      ] | str join
    )
  } else { "" }

  ([$last_exit_code (char space) $time_segment] | str join)
}

$env.ENV_CONVERSIONS = {
  "PATH": {
    from_string: {|s| $s | split row (char esep) | path expand --no-symlink }
    to_string: {|v| $v | path expand --no-symlink | str join (char esep) }
  }
  "Path": {
    from_string: {|s| $s | split row (char esep) | path expand --no-symlink }
    to_string: {|v| $v | path expand --no-symlink | str join (char esep) }
  }
}

# Directories to search for scripts when calling source or use
# The default for this is $nu.default-config-dir/scripts
const NU_LIB_DIRS = [
  ($nu.default-config-dir | path join 'scripts') # add <nushell-config-dir>/scripts
  ($nu.data-dir | path join 'completions') # default home for nushell completions
  ($nu.home-dir | path join "modules")
]

# Directories to search for plugin binaries when calling register
# The default for this is $nu.default-config-dir/plugins
$env.NU_PLUGIN_DIRS = [
  ($nu.default-config-dir | path join 'plugins') # add <nushell-config-dir>/plugins
  # ($env.NUPM_HOME | path join "bin" "plugins")
]

# To add entries to PATH (on Windows you might use Path), you can use the following pattern:
# $env.PATH = ($env.PATH | split row (char esep) | prepend '/some/path')
# An alternate way to add entries to $env.PATH is to use the custom command `path add`
# which is built into the nushell stdlib:
use std "path add"

path add ($nu.home-dir | path join .local bin)

if ($platform.computer_name == "commsys-PC58") {
  path add ($env.PATH | path join 'C:\Utilities\DbManager\1.10.0\')
  path add ($env.PATH | path join 'C:\Utilities\SysinternalsSuite\')
  path add ($env.PATH | path join 'C:\Utilities\StrawberryPerl\perl\bin')
  path add ($env.PATH | path join 'C:\Program Files (x86)\Caphyon\Advanced Installer 23.5.1\bin\x86')
  path add ($env.PATH | path join 'C:/Program Files/Microsoft Visual Studio/2022/Professional/VC/Tools/Llvm/bin')
  path add ($env.PATH | path join D:/personal/3rdPartyLibs/Qt/6.12.0/msvc2022_64/bin/)
}

if ($platform.is_windows) {
  $env.HOME = ([$env.HOMEDRIVE $env.HOMEPATH]) | path join
  path add ($env.PATH | path join $'($env."ProgramFiles(x86)")\Microsoft Visual Studio\Installer\')
  $env.JAVA_HOME = ($env.ProgramFiles | path join Java jdk-24)
}

$env.EDITOR = 'nvim'
$env._ZO_RESOLVE_SYMLINKS = 1

$env.TELEVISION_CONFIG = ($nu.home-dir | path join .config television)
$env.TOPIARY_CONFIG_FILE = ($nu.home-dir | path join config topiary languages.ncl)
$env.TOPIARY_LANGUAGE_DIR = ($nu.home-dir | path join config topiary languages)
$env.REX_CONFIG = ($nu.home-dir | path join .config rex init.lua)


if (which waku | is-not-empty) {
  $env.WAKU_QML_MODULES = (which waku | first | get path | path dirname | path join modules)
}

mkdir $"($nu.cache-dir)"

# To load from a custom file you can use:
# source ()
