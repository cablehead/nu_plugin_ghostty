# A smoke test of a built plugin: Nushell loads it, a program runs in a
# terminal, and its output comes back as HTML rows.
#
#   nu --no-config-file --plugins <path to nu_plugin_ghostty> scripts/smoke.nu

def main [] {
  let t = ghostty spawn [sh -c "printf hello-ci; sleep 5"] --cols 40 --rows 5
  mut html = ""
  for _ in 1..50 {
    $html = ($t | ghostty window 0 5 | get html)
    if ($html | str contains "hello-ci") { break }
    sleep 100ms
  }
  $t | ghostty close

  if not ($html | str contains "hello-ci") {
    error make {msg: "the program's output never reached the window"}
  }
  if (ghostty assets | length) < 2 {
    error make {msg: "the page's files are missing from the plugin"}
  }
  print "smoke: ok"
}
