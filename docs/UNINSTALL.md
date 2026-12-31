# Uninstall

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
