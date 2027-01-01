# panes

**Your terminals side by side, in one browser tab.**

<img src="images/columns.jpg" alt="Three terminals in two columns: a list of photos, a file open in Vim, and a web server's log">

Each terminal gets a column, or part of one. You open, split and close them as you work. When the columns no longer fit, the page slides to the one you're in, as [niri](https://github.com/niri-wm/niri) does with windows.

The programs run on the machine that serves the page. Close the tab and they keep running. Open it again and everything is where you left it.

<table>
<tr><td width="50%"><img src="images/slide.jpg" alt="Three columns, slid along to the last one"></td><td width="50%"><img src="images/zoom.jpg" alt="One terminal filling the page"></td></tr>
<tr><td><b>Add a column.</b> <code>n</code> opens one beside the column you're in, and <code>h</code> and <code>l</code> move between them.</td><td><b>Zoom.</b> <code>f</code> gives one terminal the whole page, and <code>f</code> again puts it back.</td></tr>
<tr><td><img src="images/keys.jpg" alt="The list of keys, open in the corner of the page"></td><td><img src="images/windows.jpg" alt="The same terminals in two browser windows"></td></tr>
<tr><td><b>See the keys.</b> <code>Cmd+K</code> lists every action, and the key for each.</td><td><b>Open a second window.</b> Both show the same terminals, as they change.</td></tr>
</table>

`Enter`, or a click, types into a terminal. `Cmd+Enter` stops typing, so the keys above work again. Off a Mac, use `Ctrl` for `Cmd`.

## Getting started

Needs a Mac with Apple silicon or Linux, [Nushell](https://www.nushell.sh), and [eget](https://github.com/zyedidia/eget) for the downloads.

```bash
git clone https://github.com/cablehead/nu_plugin_ghostty
cd nu_plugin_ghostty
eget cablehead/http-nu --to ./http-nu
eget cablehead/nu_plugin_ghostty --to ./nu_plugin_ghostty
./http-nu --datastar-rocket --store ./store \
  --plugin ./nu_plugin_ghostty 127.0.0.1:3015 demo/panes/panes.nu
```

Then open http://127.0.0.1:3015. Each new terminal runs `nu`, or your login shell where there's no `nu`. Set `GHX_PANE_CMD` to run something else.

## Make it yours

The whole server is [`panes.nu`](panes.nu), about 200 lines of Nushell, with [`panes.js`](panes.js) and [`panes.css`](panes.css) for the page. The terminals come from [nu_plugin_ghostty](../../README.md).

It's a port of [ptyZZZ's panes example](https://github.com/cablehead/ptyZZZ/tree/main/examples/panes).
