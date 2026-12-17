export const default = {
  Root: ""
  Targets: {}
  Current: ""
}

export def test-path [path: string] {
  if ($path | path exists) { true } else { false }
}

export def cfg-path [] {
  $'($nu.default-config-dir)\phpmanager\'
}

export def cfg-file [] {
  $'($nu.default-config-dir)\phpmanager\phpmanager.nuon'
}

export def try-open-cfg []: nothing -> record<ok: bool, data: record> {
  try {
    let file = open $'(cfg-file)'
    {ok: true data: $file}
  } catch {
    $default | to nuon --indent 2 | save -f $'(cfg-path)\phpmanager.nuon'
    {ok: false data: $default}
  }
}
