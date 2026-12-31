<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/logo-dark.png">
  <img src="docs/logo.png" width="420" alt="Therminal">
</picture>

**Make Windows Terminal look the way you want.**

[![Version](https://img.shields.io/github/v/release/nullMuath/therminal?label=Version&color=6c7a92)](https://github.com/nullMuath/therminal/releases/latest) ![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4) ![Windows Terminal](https://img.shields.io/badge/Windows%20Terminal-1b1c1f) ![PowerShell](https://img.shields.io/badge/PowerShell-5.1%20%7C%207-5391FE) ![Themes](https://img.shields.io/badge/Themes-100-6c7a92) ![License](https://img.shields.io/badge/License-MIT-lightgrey)

<img src="docs/screenshots/night.webp" width="760" alt="Windows Terminal with the Tokyo Night theme, a planet made of dots and PC details">

[Website](https://therminal-dev.vercel.app) • [Features](#features) • [Screenshots](#screenshots) • [Installation](#installation) • [Usage](#usage) • [Update](#update) • [Uninstall](#uninstall) • [Documentation](#documentation)

</div>

Therminal lets you customize Windows Terminal the way you like. It's a PowerShell CLI that edits `settings.json`, your PowerShell `$PROFILE` and your Fastfetch config, and backs them up before every change. [Full list of changes](docs/CHANGES.md)

## Features

| Feature | Description |
|---|---|
| **31 Builds** | Finished looks with matching colors, font, art, path and prompt. Many follow well-known setups like Pure, Agnoster, Kali's prompt and Starship's presets |
| **100 Themes** | Dark, light and retro, or change every color yourself |
| **25 Fonts** | See each one on the site. Therminal asks before it downloads one you don't have |
| **Studio** | Build your look in the browser with a live preview, then copy one command |
| **Window** | Transparency, padding, cursor, scrollbar and focus mode |
| **Effects** | Glow, scanlines, curved glass, grain and more, drawn by your graphics card |
| **Startup Screen** | 26 layouts for every new tab. Move, rename, add or remove every line, or turn your own photo into text art |
| **Prompt** | Your own text, symbol and colors, with the folder path, git branch and time where you want them |
| **Typing** | Suggestions from your history, history search on Ctrl+R and a command menu on `/`. Saved commands can have blanks to fill in |
| **Saved Looks** | `therminal save 'My look'` keeps what you see, and `therminal 'My look'` brings it back |
| **Undo** | Every change is backed up first, and you can go back to how it was before Therminal |

## Screenshots

<div align="center">

**Studio**: click any part of the terminal to change it, then copy the command.
<img src="docs/screenshots/studio.webp" width="760" alt="The Therminal studio with color settings and a live terminal preview">

<br><br>

| Retro | Light |
|:---:|:---:|
| <img src="docs/screenshots/crt.webp" width="420" alt="A green terminal with glow, scanlines and curved glass"> | <img src="docs/screenshots/paper.webp" width="420" alt="A light terminal with a mountain made of dots"> |
| Glow, scanlines and curved glass | Light themes work too |

| Command menu | Suggestions |
|:---:|:---:|
| <img src="docs/screenshots/slash.webp" width="420" alt="The command menu that opens with a slash"> | <img src="docs/screenshots/inline.webp" width="420" alt="A command from history suggested in faded text"> |
| Press `/` on an empty line | From the commands you typed before |

<br>

**Themes**: take a whole build, or only the colors.
<img src="docs/screenshots/themes.png" width="760" alt="The Therminal themes page">

</div>

## Installation

Requires **Windows Terminal** on Windows 11, or Windows 10 version 2004 and newer. Open it once before you install.

Paste this into PowerShell:

```powershell
irm https://raw.githubusercontent.com/nullMuath/therminal/main/install.ps1 | iex
```

No administrator rights needed. It saves a restore point first, and your terminal looks the same until you apply something.

For the full look you also need three free add-ons. The installer offers the ones you don't have, and `therminal extras` does the same any time.

| Add-on | What it's for |
|---|---|
| **JetBrainsMono Nerd Font** | The font in the pictures, with icons |
| **Fastfetch** | The startup screen |
| **PSReadLine 2.2** | Suggestions while you type. PowerShell 7 already has it |

Want to read the code first? Download this repository and run `install.ps1` from it.

## Usage

1. Open the [studio](https://therminal-dev.vercel.app/studio) with `therminal studio`, or start from a theme with `therminal 'Tokyo Night'`.
2. Change what you like and press **Copy command**.
3. Paste it into PowerShell. The window refreshes with your new look.
4. Changed your mind? Run `therminal undo`.

## Update

```powershell
therminal update
```

This gets the newest version and keeps your settings, themes and backups.

## Uninstall

1. To get your old look back, run this first. It puts your settings, PowerShell profile and Fastfetch files back to how they were before Therminal, so changes you made to them since are undone too.

   ```powershell
   therminal restore original
   ```

2. Then remove Therminal. It asks before it removes anything.

   ```powershell
   therminal uninstall
   ```

Skip step 1 to keep your colors and font. Your prompt, startup screen, suggestions and effects are removed either way.

| Removed | Kept |
|---|---|
| The `therminal` command and its PATH entry | Your backups, in `%USERPROFILE%\.therminal\data` |
| Its lines in your PowerShell profile | Your own lines in that profile |
| Its effects | The add-ons, since other apps may use them |

To erase everything, delete the `.therminal` folder too. That also deletes your backups. To remove the add-ons:

```powershell
winget uninstall DEVCOM.JetBrainsMonoNerdFont
winget uninstall Fastfetch-cli.Fastfetch
```

## Documentation

- [Guide](https://therminal-dev.vercel.app/guide): how to install and use everything
- [Commands](docs/COMMANDS.md): everything `therminal` can do
- [What it changes](docs/CHANGES.md): every file it touches, and how to go back

---

## License

[MIT](LICENSE) © 2026 nullMuath
