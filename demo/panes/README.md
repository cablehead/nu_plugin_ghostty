# panes

This example puts several terminals in one web page. They sit side by side in columns, like windows in [niri](https://github.com/niri-wm/niri).

<img src="images/columns.jpg" alt="A browser window showing three terminals in two columns: a list of photos, a file open in Vim, and a web server's log">

http-nu serves the page. [nu_plugin_ghostty](../../README.md) runs the terminals and turns what they show into HTML.

If you close the page, your programs keep running. If you restart http-nu, they stop, and each pane starts a new shell.

<table>
<tr><td width="50%"><img src="images/slide.jpg" alt="Three columns in a browser window too narrow for all of them"></td><td width="50%"><img src="images/zoom.jpg" alt="One terminal filling the page"></td></tr>
<tr><td>When the columns don't all fit, press <code>h</code> or <code>l</code> to move along them.</td><td>Press <code>f</code> to make one pane fill the page.</td></tr>
<tr><td><img src="images/keys.jpg" alt="The list of keys, open in the corner of the page"></td><td><img src="images/windows.jpg" alt="The same terminals in two browser windows"></td></tr>
<tr><td>Press <code>Cmd+K</code> to see the keys.</td><td>You can open the page in two windows. If you type in one, you see it in the other.</td></tr>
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
