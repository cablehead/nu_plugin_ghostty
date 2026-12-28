# nu_plugin_ghostty

nu_plugin_ghostty projects terminals into a web page as plain HTML. The terminal itself stays on the server, in [libghostty-vt](https://github.com/ghostty-org/ghostty), [Ghostty](https://ghostty.org/)'s terminal emulator as a library. The browser runs no terminal emulator: no [xterm.js](https://xtermjs.org/), no [ghostty-web](https://github.com/coder/ghostty-web). It shows the HTML it is sent and sends your keys back.

![The panes demo: commands in nu, then asciiquarium, the matrix and a mandelbrot in their own panes, moved between and zoomed](demo/panes.webp)

## The projection

The plugin runs each program in a libghostty-vt terminal on the server. The page asks for the rows it is showing, and the plugin answers with those rows as HTML, in their colours. Rows that scroll off the top stay on the server, so the page can scroll back through all of them while it holds only what is in view. After the program writes, the plugin sends a tick, and the page asks again for the rows it shows. A burst of writes, such as a long build log, makes at most one tick every 16 ms, so about 60 a second. While a program marks a redraw as in progress (synchronized output, mode 2026), the plugin holds the tick until the redraw ends, for up to 150 ms, so a page never draws half a screen.

## ghostty-term

`<ghostty-term>` is the page's side of the projection: a [Datastar Rocket](https://data-star.dev) web component in [`static/ghostty-term.js`](static/ghostty-term.js), modelled on [ptyZZZ](https://github.com/cablehead/ptyZZZ)'s [`<pty-term>`](https://github.com/cablehead/ptyZZZ/blob/main/static/pty-term.js). It parses no escape codes and keeps no terminal state; it places the rows the server sends. You put a projected terminal in a page with the tag, pointed at the address that serves it:

```html
<ghostty-term src="/term"></ghostty-term>
```

The element's files are built into the plugin too, so a server hands out the ones that match the binary it runs: `ghostty asset ghostty-term.js` and `ghostty asset ghostty-term.css`.

On a Mac, Option types glyphs, so Option+J sends `∆`, not Alt and j. `option-as-alt` makes an Option key send Alt, as Ghostty's `macos-option-as-alt` does: `left` or `right` for that key alone, `true` for both. The other key still types the glyphs a layout puts on Option, so a Danish layout keeps right Option+I for `|` while left Option+J goes to the program as Alt and j. It covers letters and digits, as a browser doesn't say what other keys make without Option.

```html
<ghostty-term src="/term" option-as-alt="left"></ghostty-term>
```

The element listens for ticks on `{src}/live`, asks `{src}/win` for rows, and posts keys, text, pastes and its size to `{src}/input`. It fits the terminal to its box, follows the live output, and stops following when you scroll up. A button then shows at its bottom right that jumps back to the bottom; the element's children, an [`ICONIFY`](https://github.com/cablehead/http-nu#html-dsl) icon say, are that button's icon. Hold Shift to select text when the program has taken the mouse.

## The plugin

[http-nu](https://github.com/cablehead/http-nu) serves those addresses by calling the plugin's commands from [Nushell](https://www.nushell.sh/). [`demo/term.nu`](demo/term.nu) is a whole server for one terminal.

```nu
let t = ghostty open work [bash -l]            # the terminal named work, started if none runs; returns the name
"ls\r" | ghostty input $t                      # type text into it
ghostty key $t ArrowUp --mods 4                # a key, as a browser names it
"two\nlines" | ghostty paste $t                # paste, bracketed if the program asked for that
ghostty resize $t 120 40
ghostty mouse $t press --button left --x 4 --y 2
ghostty focus $t true
ghostty window $t 1200 30                      # rows from 1200, as HTML: {fp, top, total, base, gen, rows, cols, links, html}
ghostty window $t 1200 30 --fp $fp             # {unchanged: true} if nothing changed
ghostty changes $t                             # the ticks: a record after the program writes, at most 60 a second
ghostty palette $t                             # the <style> block the HTML's colours refer to
ghostty info $t                                # {started, total, base, gen, rows, cols, seq, alive}, and the exit code once it ends
ghostty close $t                               # end the program, and free its name
ghostty changes --all                          # every terminal's ticks on a single stream, each with its name as `term`
ghostty assets                                 # the page's files built into the plugin: [ghostty-term.js ghostty-term.css]
ghostty asset ghostty-term.js                  # one of them, as text, to serve
```

A terminal is its name, so a server has nothing to save about it: it opens the name again after a restart, and names it in every command. While the terminal's program runs, `ghostty open` gives it back as it is, with its text, its size and its program, whatever command and size are asked for. Once the program has ended, its rows stay to read, and the next `ghostty open` starts a new program under the name. `started`, in `ghostty info` and in each tick, is when the program started, in milliseconds since 1970. A new program has a later one, even in a plugin that has itself been started again, so a page that finds it changed drops the rows it holds.

Row 0 is the oldest line kept. A terminal keeps 10,000 lines of scrollback unless you pass `--scrollback`. Once that is full, each new line pushes the oldest out and every row's number drops by one. `base` counts the rows pushed out, so row `i` has the id `base + i` for as long as it exists, and a page scrolled back can stay on the same rows while the output pours on. Ids compare only within one `gen`, which changes when the rows are numbered afresh: a resize that rewraps them, a reset, or a switch to or from the alternate screen. The ticks carry `base` and `gen` too. Mouse and focus reports reach the program only when it asked for them, as in any terminal.

## Links

`ghostty window` finds web addresses in the terminal's text and returns them as `links`, so the page can make them clickable. An address that wraps across rows is still found whole. The plugin uses [Ghostty's own rule](https://github.com/ghostty-org/ghostty/blob/main/src/config/url.zig) for where an address ends, so `Rust_(video_game)` keeps its brackets and a full stop after an address is left out. Only http, https and mailto addresses become links, including the ones a program marks itself with [OSC 8](https://gist.github.com/egmontkob/eb114294efbcd5adb1944c9f3cb5feda).

## Demos

The demos run under [http-nu](https://github.com/cablehead/http-nu) with `--datastar-rocket`.

[`demo/term.nu`](demo/term.nu) projects one terminal into a page:

```sh
http-nu --datastar-rocket --plugin ./nu_plugin_ghostty 127.0.0.1:3012 demo/term.nu
```

[`demo/panes.nu`](demo/panes.nu) projects many, in columns, after [ptyZZZ's panes example](https://github.com/cablehead/ptyZZZ/tree/main/examples/panes). You open, split and close panes while the page is up, and every open window follows along. Cmd+K shows the keys. Every pane's ticks reach the page on a single stream. Each pane runs `nu` if it's on your PATH, or your login shell if not; `GHX_PANE_CMD` runs something else.

```sh
http-nu --datastar-rocket --store ./store --plugin ./nu_plugin_ghostty 127.0.0.1:3015 demo/panes.nu
```

## Build

Each [release](https://github.com/cablehead/nu_plugin_ghostty/releases) has the plugin built for macOS on Apple silicon, static for Linux on x86_64 and aarch64, and for Windows on x86_64, each with its sha256. A tag `v<version>` builds them as below (`.github/workflows/release.yml`). Every push and pull request to main builds the same four and runs [`scripts/smoke.nu`](scripts/smoke.nu) on each in Nushell (`.github/workflows/ci.yml`).

The build needs [Zig](https://ziglang.org/) 0.17.1 and [libghostty-vt](https://github.com/ghostty-org/ghostty) 1.0.1, built from Ghostty's source with [`vt-rows-dropped.patch`](vt-rows-dropped.patch). The patch adds the count of rows pushed out of the scrollback, which `base` comes from; libghostty-vt doesn't keep one yet. Build it, point `VT` at where it went, and add the plugin to Nushell with [`plugin add`](https://www.nushell.sh/book/plugins.html):

```sh
git clone --branch vt-1.0.1 https://github.com/ghostty-org/ghostty
git -C ghostty apply ../nu_plugin_ghostty/vt-rows-dropped.patch
(cd ghostty && zig build --fetch=needed -Demit-lib-vt)  # first: Zig 0.17.1 crashes when a build downloads a package
(cd ghostty && zig build -Demit-lib-vt -Doptimize=ReleaseFast --prefix "$PWD/../vt")
VT=$PWD/vt ZIG=path/to/zig ./nu_plugin_ghostty/build.sh
plugin add ./nu_plugin_ghostty/nu_plugin_ghostty
```

The build script, [`build.sh`](build.sh), builds for the machine it runs on, macOS or Linux, or for `TARGET`. A static build for any x86_64 Linux, as built on x86_64 Linux:

```sh
(cd ghostty && zig build -Demit-lib-vt -Doptimize=ReleaseFast -Dtarget=x86_64-linux-musl --prefix "$PWD/../vt-linux")
VT=$PWD/vt-linux ZIG=path/to/zig TARGET=x86_64-linux-musl ./nu_plugin_ghostty/build.sh
```

For Windows, `TARGET=x86_64-windows-gnu` makes `nu_plugin_ghostty.exe`, from a Linux or macOS machine or from Git Bash on Windows. It needs Windows 10 1809 or later: each program runs on a pseudoconsole (ConPTY), [`pty_win.zig`](pty_win.zig). The console host built into Windows passes on fewer mouse modes than a Unix pty, so a program's mouse reporting may not get through.

```sh
(cd ghostty && zig build -Demit-lib-vt -Doptimize=ReleaseFast -Dtarget=x86_64-windows-gnu --prefix "$PWD/../vt-windows")
VT=$PWD/vt-windows ZIG=path/to/zig TARGET=x86_64-windows-gnu ./nu_plugin_ghostty/build.sh
```

[`scripts/open.nu`](scripts/open.nu) checks a built plugin's commands on macOS or Linux:

```sh
nu --no-config-file --plugins ./nu_plugin_ghostty scripts/open.nu
```

## License

MIT. See [LICENSE](LICENSE).
