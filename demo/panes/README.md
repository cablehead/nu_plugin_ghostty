# panes

A terminal multiplexer in a web page. It is a [niri](https://github.com/niri-wm/niri)-style strip of terminals that you open, split and close at runtime.

<img src="images/columns.jpg" alt="A browser window showing three terminals in two columns: a list of photos, a file open in Vim, and a web server's log">

The terminals run on the server, in [nu_plugin_ghostty](../../README.md). The page gets their rows as HTML, so the browser runs no terminal emulator. All the terminals share one stream.

The programs keep running when you close the page. Restarting http-nu starts a new shell in each pane.

<table>
<tr><td width="50%"><img src="images/slide.jpg" alt="Two columns in a browser window too narrow for both"></td><td width="50%"><img src="images/zoom.jpg" alt="One terminal filling the page"></td></tr>
<tr><td>Each column is at least 100 characters wide. When they don't all fit, the strip slides to the one you're in.</td><td><code>f</code> zooms one pane to fill the page.</td></tr>
<tr><td><img src="images/keys.jpg" alt="The list of keys, open in the corner of the page"></td><td><img src="images/windows.jpg" alt="The same terminals in two browser windows"></td></tr>
<tr><td><code>Cmd+K</code> lists the keys.</td><td>Every window on the page shows the same terminals.</td></tr>
</table>

## Keys

| key | action |
|---|---|
| `n` | open a column |
| `s` | split the column |
| `h` `l` | go to the previous or next column |
| `k` `j` | go to the previous or next pane |
| `f` | zoom |
| `Enter` | type into the pane |
| `Cmd+Enter` | stop typing |
| `Cmd+K` then `x` | close the pane |

On Linux, use `Ctrl` for `Cmd`.

## Run

You need [Nushell](https://www.nushell.sh) and [eget](https://github.com/zyedidia/eget), on Linux or a Mac with Apple silicon.

```bash
git clone https://github.com/cablehead/nu_plugin_ghostty
cd nu_plugin_ghostty
eget cablehead/http-nu --to ./http-nu
eget cablehead/nu_plugin_ghostty --to ./nu_plugin_ghostty
./http-nu --datastar-rocket --store ./store \
  --plugin ./nu_plugin_ghostty 127.0.0.1:3015 demo/panes/panes.nu
```

Then open http://127.0.0.1:3015.

Each pane runs `nu`, or your login shell if `nu` isn't installed. Set `GHX_PANE_CMD` to run something else.

This is a port of [ptyZZZ's panes example](https://github.com/cablehead/ptyZZZ/tree/main/examples/panes).
