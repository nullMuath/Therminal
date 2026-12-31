# Commands

| Command | What it does |
|---|---|
| `therminal studio` | opens the studio in your browser |
| `therminal edit` | opens the look you have now in the studio |
| `therminal guide` | opens the guide |
| `therminal list` | lists every theme, yours included |
| `therminal 'Tokyo Night'` | uses a theme |
| `therminal --apply <code>` | uses a build from the studio |
| `therminal --apply` | does the same, read from your clipboard |
| `therminal save 'My look'` | keeps everything you see now, and `therminal 'My look'` brings it back |
| `therminal saved` and `therminal delete 'My look'` | list your saved looks, or delete one |
| `therminal font 'Fira Code'` | uses a font, and offers to download it |
| `therminal undo` and `therminal redo` | go back or forward one change |
| `therminal backups` | lists every backup |
| `therminal restore 3` | goes back to backup number 3 |
| `therminal restore original` | goes back to before Therminal |
| `therminal focus on` | hides the title bar (`on` or `off`) |
| `therminal suggestions list` | shows suggestions as a list (`inline`, `list` or `off`) |
| `therminal add 'name' 'command'` | adds a command to the `/` menu, where `{url}` is a blank to fill in |
| `therminal commands` | opens the `/` menu for editing |
| `therminal menu off` | turns the `/` menu off |
| `therminal extras` | checks for the font, Fastfetch and PSReadLine, and installs them |
| `therminal shortcuts` | lists the keyboard shortcuts |
| `therminal log` | shows what changed and when |
| `therminal update` | gets the newest version |
| `therminal uninstall` | removes Therminal and keeps your backups |

`therminal help` lists the rest.

If PowerShell says `therminal` isn't recognized, close Windows Terminal and open it again.

## Installing the add-ons yourself

| Add-on | Command |
|---|---|
| JetBrainsMono Nerd Font | `winget install DEVCOM.JetBrainsMonoNerdFont` |
| Fastfetch | `winget install Fastfetch-cli.Fastfetch` |
| PSReadLine 2.2 | `Install-Module PSReadLine -Scope CurrentUser -Force -SkipPublisherCheck` |

Colors, window settings and effects work without them.
