# Same heists but more beautiful

**A vanilla+ PAYDAY 2 modpack for Windows · Steam x64 · Version 1.4**

[**Download the installer ZIP**](https://github.com/Slulisee/same-heists-but-more-beautiful/releases/download/v1.4/SHMB-1.4.zip) · [**Installation guide & mod list**](https://slulisee.github.io/same-heists-but-more-beautiful/) · [Direct mirror](https://raw.githubusercontent.com/Slulisee/same-heists-but-more-beautiful/main/docs/downloads/SHMB-1.4.zip) · [Checksum](docs/downloads/SHMB-1.4.zip.sha256)

<a href="https://slulisee.github.io/same-heists-but-more-beautiful/"><img src="docs/assets/vault.gif" width="100%" alt="Heist masks in front of an open vault filled with gold. Open the installation guide."></a>

Play with up to six people through BigLobby, or keep the standard four-player setup. Both profiles include a curated texture selection, midday lighting, a custom ReShade preset, QuickChat pings and clearer objective timers. Weapon balance, XP, difficulty and the economy stay as they are.

## Install

1. Download **SHMB-1.4.zip** above. Use the installer asset. GitHub’s automatically generated source archives include the entire website and development files.
2. Extract **everything** into a new local folder outside Steam. Keep this folder for play and recovery. Have about **8 GiB free** for setup and a connection for about **2 GiB** of downloads. We recommend [WinRAR](https://www.rarlab.com/download.htm) or [7-Zip](https://www.7-zip.org/).
3. Back up other mods and presets. Start Steam, close PAYDAY 2 and run **`1 - Install.cmd`** from the top level. If prompted, review the five unsigned PowerShell scripts. Type **Y** only if you trust this copy. Wait for **READY**. On a repeat run, use `Check setup.cmd` to confirm the installation.

Setup may park existing mod folders until you restore them. It does not change the desktop, driver settings or resolution, and it makes no permanent PowerShell policy changes. Managed PCs that require signed scripts may need help from their administrator.

## Pick a launcher

| Players | Everyone launches | Matchmaking |
| --- | --- | --- |
| 1–4 | `3 - Play Standard.cmd` | Normal matchmaking, VanillaHUD Plus, achievement runs |
| 5–6 | `2 - Play BigLobby.cmd` | Steam only, six seats including the host, up to three bots |

Close the game before switching. In BigLobby, check **SteamMM** on the title screen, then invite the group through Steam. BigLobby is experimental. Achievement progress pauses when more than four seats are configured.

## Play and recover

- Tap the middle mouse button to ping. Hold **Z** for crew calls, **X** for markers, and press **J** to clear your markers.
- **Scroll Lock** toggles ReShade. **Shift + F7** opens its controls. Leave experimental contact AO off in co-op.
- If the game folder is missing, drag the Steam folder containing `PAYDAY2.exe` onto the launcher.
- If 1.2 or 1.3 stopped at HTTP 404, keep the download cache. Extract 1.4 to a new folder and run its installer. Completed files with matching hashes are reused.
- With the game closed, use **4** to go back to Blue Hour, **5** to remove graphics only, or `Restore previous setup.cmd` to restore the previous setup. Keep the in-game CrewPlus folder and backups intact.

## Verify the download

From PowerShell in your download folder, run `Get-FileHash -LiteralPath '.\SHMB-1.4.zip' -Algorithm SHA256`. Compare the result with this release’s SHA-256.

```text
58fd9eb7cffad9b016801eae47d5fcd8ccc34fc3673fed5114fd3b7b4eed5c22
```

The installer validates its manifest and the downloads. The checksum detects changes to the archive. It does not certify the publisher.

## Project files

[Installer source](installer/) · [Credits and third-party terms](CREDITS.md) · [Release history and test coverage](CHANGELOG.md) · [Report a problem](https://github.com/Slulisee/same-heists-but-more-beautiful/issues)

The authors host their original files. The ZIP contains the installer, settings, selection lists, shaders, and guides. The game and third-party mod archives are separate. No Python or GitHub account is needed to play.

Independent community project by Slulisee. Unaffiliated with the developers or publishers of PAYDAY 2.
