# muse-gui-server

A tiny loopback-only GUI control server for Windows, written in PowerShell.
It lets a local agent take screenshots, move/click the mouse, type text and
send keystrokes through plain HTTP on `127.0.0.1` — no third-party binaries,
no public port, fully auditable (~120 lines).

## Why

Cloud desktops and headless Windows boxes often have no SSH and no public IP.
Paired with a tunnel/agent that can run local commands, this server gives an
AI agent eyes and hands on the desktop: screenshot → decide → click/type.

## Run

```powershell
powershell -STA -WindowStyle Hidden -ExecutionPolicy Bypass -File gui-server.ps1
```

> `-STA` is required; without it the WinForms calls hang.

## API (127.0.0.1:18711)

| Endpoint | Description |
|---|---|
| `GET /health` | returns `ok` |
| `GET /shot` | JPEG screenshot scaled to 960px wide |
| `GET /move?x=&y=` | move cursor, returns read-back position |
| `GET /click?x=&y=` | left click at coordinates |
| `GET /type?text=` | type text (SendKeys, escaped) |
| `GET /key?k=ESC` | send a key (ESC/ENTER/TAB/arrows/…) |

## keepalive.ps1

Nudges the cursor 1px and back. Schedule it every ~45 minutes to stop
cloud desktops from idle-sleeping while an agent is working.

## Security

Binds loopback only. Anyone who can already run local commands can use it —
that is the intended trust boundary. Do not expose the port publicly.

## License

MIT
