<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/banner-dark.webp">
  <img src="docs/banner-light.webp" alt="Therminal, with five different Windows Terminal looks above its name">
</picture>

Make Windows Terminal look the way you want.

[![Version](https://img.shields.io/github/v/release/nullMuath/Therminal?label=Version&color=6c7a92)](https://github.com/nullMuath/Therminal/releases/latest) ![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-6c7a92) [![License](https://img.shields.io/badge/License-MIT-6c7a92)](LICENSE)

[Website](https://therminal-dev.vercel.app) • [Features](#features) • [Builds](#builds) • [Typing](#typing) • [Installation](#installation) • [Usage](#usage) • [Documentation](#documentation)

</div>

Therminal lets you customize Windows Terminal the way you like, and makes typing in it faster. Design your look in the browser, copy one command and paste it. Your settings are backed up before every change, and `therminal undo` takes it back.

## Features

| Looks | Typing |
|---|---|
| **Studio** with a live preview | **Suggestions** from your history |
| **Builds** and color themes | **History search** on `Ctrl+R` |
| **Startup screen** with art or your photo | **Command menu** on `/` |
| **Prompt** with path, git and time | **Saved commands** with blanks to fill in |
| **Effects** like glow and curved glass | **Shortcuts** you pick yourself |

## Builds

Click one to open it in the studio, or [see them all](https://therminal-dev.vercel.app/themes).

<p align="center">
  <a href="https://therminal-dev.vercel.app/studio?build=Kali%20Box"><img src="docs/builds/kali-box.webp" width="32%" alt="The Kali Box build"></a>
  <a href="https://therminal-dev.vercel.app/studio?build=Gruvbox%20Rainbow"><img src="docs/builds/gruvbox-rainbow.webp" width="32%" alt="The Gruvbox Rainbow build"></a>
  <a href="https://therminal-dev.vercel.app/studio?build=Mount%20Fuji"><img src="docs/builds/mount-fuji.webp" width="32%" alt="The Mount Fuji build"></a>
  <a href="https://therminal-dev.vercel.app/studio?build=Dawn%20Rose"><img src="docs/builds/dawn-rose.webp" width="32%" alt="The Dawn Rose build"></a>
  <a href="https://therminal-dev.vercel.app/studio?build=Amber%20Terminal"><img src="docs/builds/amber-terminal.webp" width="32%" alt="The Amber Terminal build"></a>
  <a href="https://therminal-dev.vercel.app/studio?build=Shrine%20Garden"><img src="docs/builds/shrine-garden.webp" width="32%" alt="The Shrine Garden build"></a>
</p>

## Studio

<p align="center">
  <a href="https://therminal-dev.vercel.app/studio"><img src="docs/screenshots/studio.webp" width="820" alt="The Therminal studio, in its simple view, with looks on the left and a live terminal preview"></a>
</p>

Change the colors, font, window, effects, prompt and startup screen, and see it right away. It starts with a few simple steps, and **Advanced** has every setting.

Want to change the look you already have? `therminal edit` opens the studio with it. When you like a look, `therminal save 'My look'` keeps it and `therminal 'My look'` brings it back.

## Typing

| Suggestions | Suggestions as a list |
|:---:|:---:|
| <img src="docs/screenshots/inline.webp" alt="The rest of an older git command shown in faded text"> | <img src="docs/screenshots/list.webp" alt="Two matching commands from history in a list"> |
| Press the right arrow to take it | Press `F2` to see several at once |

| Command menu | History search |
|:---:|:---:|
| <img src="docs/screenshots/slash.webp" alt="The command menu, with commands on the left and what they do on the right"> | <img src="docs/screenshots/history.webp" alt="Three older commands that contain npm"> |
| Press `/` on an empty line | Press `Ctrl+R` and type any part |

### Your own commands

Add the commands you use often to the `/` menu. Put a blank where something changes, and the menu asks you for it.

```powershell
therminal add 'yt mp3' 'yt-dlp -x --audio-format mp3 {url}'
```

- Already typed it? Press `Alt+S` to save that line.
- Want a choice? `{quality=1080|720}` lets you pick from a list.
- Don't want one of these? You can turn suggestions, history search and the menu off one by one.

## Installation

You need **Windows Terminal** on Windows 11, or Windows 10 version 2004 and newer. Open it once before you install, then paste this into PowerShell:

```powershell
irm https://raw.githubusercontent.com/nullMuath/Therminal/main/install.ps1 | iex
```

You don't need administrator rights, and your terminal looks the same until you pick something.

<details>
<summary><b>Add-ons for the full look</b></summary>
<br>

The installer offers the ones you don't have, and `therminal extras` does the same any time.

| Add-on | What it's for |
|---|---|
| **A Nerd Font** | Icons |
| **Fastfetch** | The startup screen |
| **PSReadLine 2.2** | Suggestions while you type. PowerShell 7 already has it |

</details>

## Usage

1. Open the studio with `therminal studio`, or start from a theme with `therminal 'Tokyo Night'`.
2. Change what you like and press **Copy command**.
3. Paste it into PowerShell. The window changes right away.
4. Changed your mind? Run `therminal undo`.

| Command | What it does |
|---|---|
| `therminal edit` | opens the look you have now in the studio |
| `therminal list` | lists every theme |
| `therminal font 'Fira Code'` | changes the font |
| `therminal suggestions list` | shows suggestions as a list (`inline`, `list` or `off`) |
| `therminal commands` | opens your `/` menu for editing |
| `therminal restore original` | goes back to before Therminal |
| `therminal update` | gets the newest version and keeps your settings |

[See all commands](docs/COMMANDS.md)

## Documentation

- [Guide](https://therminal-dev.vercel.app/guide): how to install and use everything
- [Commands](docs/COMMANDS.md): everything `therminal` can do
- [What it changes](docs/CHANGES.md): every file it touches, and how to go back
- [Uninstall](docs/UNINSTALL.md): how to remove it, and what stays

## License

[MIT](LICENSE) © 2026 nullMuath
