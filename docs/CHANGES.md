# What it changes

| File | What happens |
|---|---|
| Windows Terminal's `settings.json` | Therminal changes the settings you picked and keeps your profiles and shortcuts. With a startup screen, PowerShell also starts without its own welcome text. Comments in the file are lost, but your backup has them. |
| Your PowerShell profile | Therminal adds up to three marked blocks and leaves your own lines alone. |
| `.config\fastfetch` | Therminal replaces `config.jsonc` and `ascii.txt` if you use the startup screen. |
| `.therminal` | The command itself, your backups, saved themes and command list. |
| Your PATH | The installer adds `.therminal\bin` for your account. |
| PowerShell's script permission | The installer asks before changing it to RemoteSigned. |

## Going back

Before every change, Therminal copies your settings, profiles and Fastfetch files. It checks the new versions first, and if a write fails, it puts the old ones back.

- `therminal undo` goes back one change.
- `therminal restore original` goes back to before Therminal.

## Shared builds

Commands from the studio are read as data and never run as code. Therminal refuses anything outside its list of options, and shared startup screens can't run programs.
