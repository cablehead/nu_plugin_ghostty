# A smoke test of a built plugin: Nushell loads it, a program runs in a
# terminal, and its output comes back as HTML rows. A program that exits on
# its own reports its code, and one that reads a line gets what
# `ghostty input` types. On Windows the programs are cmd's.
#
#   nu --no-config-file --plugins <path to nu_plugin_ghostty> scripts/smoke.nu

def on-windows [] { $nu.os-info.name == "windows" }

# Waits up to ten seconds for the terminal's window to show `text`.
def wait-for [t: int, text: string, what: string] {
  for _ in 1..100 {
    if ($t | ghostty window 0 5 | get html | str contains $text) { return }
    sleep 100ms
  }
  error make {msg: $"($what): ($text) never reached the window"}
}

def main [] {
  let t = if (on-windows) {
    ghostty spawn [cmd /c "echo hello-ci& ping -n 6 127.0.0.1 >nul"] --cols 40 --rows 5
  } else {
    ghostty spawn [sh -c "printf hello-ci; sleep 5"] --cols 40 --rows 5
  }
  wait-for $t hello-ci "the program's output"
  $t | ghostty close

  let t = if (on-windows) {
    ghostty spawn [cmd /c "echo bye-ci& exit 3"] --cols 40 --rows 5
  } else {
    ghostty spawn [sh -c "printf bye-ci; exit 3"] --cols 40 --rows 5
  }
  wait-for $t bye-ci "a program that exits at once"
  mut info = ($t | ghostty info)
  for _ in 1..100 {
    if not $info.alive { break }
    sleep 100ms
    $info = ($t | ghostty info)
  }
  $t | ghostty close
  if $info.alive or $info.code != 3 {
    error make {msg: $"a program that exits with 3 ended as ($info | to nuon)"}
  }

  let t = if (on-windows) {
    ghostty spawn [cmd /v:on /c "set /p x=& echo got-!x!& ping -n 6 127.0.0.1 >nul"] --cols 40 --rows 5
  } else {
    ghostty spawn [sh -c "read x; echo got-$x; sleep 5"] --cols 40 --rows 5
  }
  $t | ghostty input "typed\r"
  wait-for $t got-typed "typed input"
  $t | ghostty close

  if (ghostty assets | length) < 2 {
    error make {msg: "the page's files are missing from the plugin"}
  }
  print "smoke: ok"
}
