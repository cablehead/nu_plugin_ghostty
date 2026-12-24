# What ghostty open promises, checked against the plugin itself:
#
#   nu --no-config-file --plugins ./nu_plugin_ghostty scripts/open.nu

use std/assert

# the rows of a terminal as text
def text [name: string]: nothing -> string { ghostty window $name 0 500 | get html | str replace --all --regex '<[^>]+>' '' }
def until [what: string, check: closure] {
  for _ in 1..100 { if (do $check) { return }; sleep 50ms }
  error make --unspanned {msg: $"never: ($what)"}
}
def fails [with: string, run: closure] {
  let said = try { do $run; "" } catch {|e| $e.msg }
  assert ($said | str contains $with) $"said ($said | to nuon), not ($with)"
}

# open gives the name, which every command takes first
let a = ghostty open a [sh] --cols 90 --rows 20
assert equal $a "a"
"echo in-$((40 + 2))-a\r" | ghostty input $a
until "a shows what was typed" { text a | str contains "in-42-a" }
let first = ghostty info $a

# opening again changes nothing, whatever command and size are asked for
assert equal (ghostty open a [sh -c "echo another; exit 5"] --cols 40 --rows 10) "a"
let again = ghostty info a
assert equal ($again | select started cols rows alive) ($first | select started cols rows alive)
assert (text a | str contains "in-42-a")

# another name is another terminal
ghostty open b [sh] | ignore
"echo in-$((40 + 3))-b\r" | ghostty input b
until "b shows what was typed" { text b | str contains "in-43-b" }
assert not (text a | str contains "in-43-b")
assert not (text b | str contains "in-42-a")

# the rest of the commands, by name
"echo pasted" | ghostty paste a
ghostty key a Enter
until "the paste ran" { (text a | split row "pasted" | length) > 2 }
ghostty resize a 80 24
assert equal (ghostty info a | select cols rows) {cols: 80 rows: 24}
ghostty focus a true
ghostty mouse a press --button left --x 1 --y 1
assert (ghostty palette a | str starts-with "<style")

# a program that ended keeps its rows until the next open, which starts a
# new one: other rows, and a later start
"exit 3\r" | ghostty input a
until "a ended" { not (ghostty info a).alive }
assert equal (ghostty info a).code 3
assert (text a | str contains "in-42-a")
assert equal (ghostty changes a | get 0 | select alive code started) {alive: false code: 3 started: $first.started}
ghostty open a [sh] | ignore
let next = ghostty info a
assert $next.alive
assert ($next.started > $first.started)
assert not (text a | str contains "in-42-a")

# every terminal's ticks name it and its program's start
let ticks = job spawn { ghostty changes --all | where alive == false | first | job send 0 }
sleep 200ms
ghostty close a
assert equal (job recv --timeout 5sec | select term started) {term: a started: $next.started}

# what it says when it can't
fails "no terminal named a" { ghostty info a }
fails "name the terminal" { ghostty open "" [sh] }
assert equal (scope commands | where name == "ghostty spawn") []
ghostty close b
print "ok"
