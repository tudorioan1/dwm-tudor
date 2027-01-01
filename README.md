<div align="center">
  <img src="./dwm.png" alt="dwm-logo" width="185" height="230"/>
  

  # **dwm - dynamic window manager**
  ### dwm is an extremely ***fast***, ***small***, and ***dynamic*** window manager for X.
  
![DWM Version](https://img.shields.io/badge/DWM_Tudor-v1.08-005577?style=for-the-badge&logo=c&logoColor=white)
[![Last Commit](https://img.shields.io/github/last-commit/tudorioan1/dwm-tudor?style=for-the-badge&logo=github)](https://github.com/tudorioan1/dwm-tudor/commits)
![Made for Debian, Arch, Fedora and openSUSE Tumbleweed](https://img.shields.io/badge/Made%20for-Debian%20%7C%20Arch%20%7C%20Fedora%20%7C%20Tumbleweed-1793D1?style=for-the-badge&logo=linux&logoColor=white)
[![Bazzite image](https://img.shields.io/badge/Bazzite-image-7B4FCF?style=for-the-badge&logo=linux&logoColor=white)](https://github.com/tudorioan1/bazzite-dwm-tudor)

</div>

---
> **Note:** This is a personal project and still a work in progress. It is built around my own workflow and assumes some familiarity with Linux and window managers, so a little troubleshooting after installing is to be expected.



A minimalist and fast desktop experience built for keyboard-driven work. It includes numerous patches and customizations for a productive workflow on **Arch Linux, Fedora, Debian/Ubuntu and openSUSE Tumbleweed** with X11 (Wayland is not supported). There is also a [Bazzite image](#bazzite-image).



## Desktop Features & Integrations

- **Polybar desktop bar** — replaces the built-in dwm bar and supports a separate bar on each monitor.
- **Window swallowing** — terminals absorb child GUI windows
- **EWMH** compliance — proper desktop/tag reporting for external tools
- **Pertag** — independent layouts, master counts, and sizing per tag
- **Flexible tiling (Cfact)** — adjust the size factor of individual windows in tiled layouts.
- **Movestack** — reorder windows in the stack with keybinds
- **Systray** — built-in system tray (disabled by default when using Polybar)
- **Fullscreen** — actual and fake fullscreen toggle (3-state)
- **Window icons** — title bar icons via `_NET_WM_ICON`
- **Cursor Warp:** Configurable pointer warping, disabled by default.
- **Noborder** — auto-remove borders when only one window is visible
- **Multi-monitor** — Xinerama support with per-monitor Polybar bars
- **Live theming** — 17 themes that restyle dwm, Polybar, rofi and the terminal at once
- **Control Center** — compact GTK 3 settings panel (<kbd>SUPER</kbd> + <kbd>F1</kbd>) for themes, system health and quick actions
- **Lock screen** — `dwm-lock` shows a random wallpaper from `~/Pictures/backgrounds` (scaled to the monitor's resolution) with a clock and a password box (your normal login password).
- **Auto sleep** — the computer suspends after 15 minutes without input by default; change it (or turn it off) in the Control Center → *Sleep Timer*. Fullscreen windows never trigger it
- **Wallpaper picker** — compact GTK 3 grid opened from Polybar, with thumbnail previews and active-theme colors
- **Power menu** — lightweight Rofi menu for lock, suspend, log out, reboot and shutdown, with confirmation for disruptive actions
- **Window animations** — using picom, less than 120 MB of RAM used in the background

## Installation

> **Important** : If you install my configuration of dwm on a system where other dotfiles were installed, existing files may be overwritten (including `~/.xinitrc`, `~/.config/dwm-tudor/` and the Polybar, rofi and dunst configs). Back them up first.

Run the installer as a **normal user, not as root** (it calls `sudo` when needed).
> **Choose what distro you have installed and run the command below.**

Fedora :
```bash
git clone https://github.com/tudorioan1/dwm-tudor && cd dwm-tudor && chmod +x ./install-fedora.sh && ./install-fedora.sh
```
Debian/Ubuntu :
```bash
git clone https://github.com/tudorioan1/dwm-tudor && cd dwm-tudor && chmod +x ./install-debian.sh && ./install-debian.sh
```
Arch :
```bash
git clone https://github.com/tudorioan1/dwm-tudor && cd dwm-tudor && chmod +x ./install-arch.sh && ./install-arch.sh
```
openSUSE Tumbleweed :
```bash
git clone https://github.com/tudorioan1/dwm-tudor && cd dwm-tudor && chmod +x ./install-opensuse.sh && ./install-opensuse.sh
```

### openSUSE Tumbleweed

The Tumbleweed installer (`install-opensuse.sh`) is careful with `zypper`:

- Every installation is previewed first. If zypper would remove, downgrade or replace packages, it shows them and asks before continuing (the default is **no**).
- A third-party OBS repository is added only if you agree, with a low priority.
- The Nerd Fonts are downloaded from upstream, because they are not packaged for openSUSE.
- If `nwg-look` is not available in your repositories, use `lxappearance` or build `nwg-look` from source.
- Packages that could not be installed are listed at the end of the run.

### Bazzite image

Using Bazzite? There is a ready-made image with dwm-tudor: **[tudorioan1/bazzite-dwm-tudor](https://github.com/tudorioan1/bazzite-dwm-tudor)**. Follow the instructions in that repository; do not run the installers above on Bazzite.


## Screenshots
<table>
  <tr>
    <td align="center">
      <b>Desktop</b><br><br>
<img width="1920" height="1080" alt="image" src="https://github.com/user-attachments/assets/6dec0483-134f-4a72-a866-c036b611268f" />
    </td>
  </tr>
</table>
<table>
  <tr>
    <td align="center">
      <b>Rofi App Launcher</b><br><br>
      <img src="screenshots/rofi-launcher.png" width="480" alt="Rofi Launcher">
    </td>
    <td align="center">
      <b>Control Center</b><br><br>
      <img src="screenshots/controlcenter.png" width="480" alt="DWM Tudor Control Center">
    </td>
  </tr>
</table>



### What the installers add

- **Fonts:** JetBrainsMono Nerd Font and MesloLGS Nerd Font Mono (packages `ttf-jetbrains-mono-nerd` and `ttf-meslo-nerd` on Arch, upstream Nerd Fonts download on Fedora/Debian/Tumbleweed).
- **Icons:** the **Papirus** icon theme (`papirus-icon-theme`), already used by rofi and dunst.
- `dwm-session` is installed by `make install`; no manual copy step is needed.

### Optional settings (asked at the end of the installer)

All three are optional: press <kbd>Enter</kbd> for yes, <kbd>n</kbd> for no. Nothing is changed when the installer runs without a terminal.

- **GTK look:** *Materia-dark* theme, *Papirus-Dark* icons, *Inter NF Propo* fonts and the *Bibata-Modern-Ice* cursor (the cursor is downloaded from upstream; the theme and icons come from your distro's packages). If you answer no, your current GTK theme, icons and cursor stay as they are.
- **Bash prompt:** installs my customised bash prompt from [tudorioan1/mybash](https://github.com/tudorioan1/mybash) (cloned to `~/mybash`).
- **Default web browser:** the installer lists the browsers installed on your system (native, Flatpak and Snap) and writes your choice to `~/.config/mimeapps.list`.


## TODOs

My roadmap for this setup.

- [x] Improving the control center with more features
- [x] Clean the code a little bit

### Post-Install Setup

**Option A — Display Manager** (SDDM, GDM, LightDM, etc.):
Log out, select **dwm** from the session menu, and log back in.

**Option B — startx**:
The installer places `.xinitrc` in your home directory. Start from TTY with:
```bash
startx
```

---
**The `.xinitrc` disables screen blanking/DPMS (prevents NVIDIA GPU issues on wake), launches Polybar, and starts dwm.
For changing display resolution or refresh rate, use the **Display** page of the Control Center (it saves to `~/.xprofile`), or put an xrandr command (Eg. xrandr --output HDMI-1 --mode 1920x1080 --rate 144) in your `.xprofile`.**

---

## Updating

Open the **Control Center** (`SUPER+F1`) and go to **Updates**. It shows whether a newer version exists and what changed, and **Update now** does the rest: it downloads the project, builds it, asks for your password and installs it, with the progress shown in the window.

The project is kept in a clean clone at `~/.config/dwm-tudor/repo`. It is reset before every update, so don't edit files there; your own settings in `~/.config/dwm-tudor` are never touched. Log out and back in after an update.

The same thing from a terminal: `dwm-update`.

---

## Autostart

There are three ways to start your own programs when you log in:

1. **`~/.xprofile`** (recommended for your own commands). A plain shell file that `dwm-session` runs just before dwm starts, so it also works with `startx`. The Control Center keeps its saved display settings in a marked block of this file; add your own lines outside that block. End long-running programs with `&`, otherwise the session waits for them.

   ```sh
   # ~/.xprofile
   nm-applet &
   xrandr --output DP-4 --mode 1920x1080 --rate 180
   ```

2. **`~/.local/share/dwm-tudor/scripts/autostart.sh`**. dwm-tudor's own startup script (compositor, bar, tray apps). You can add a line to it, but `make install` keeps your edited copy, so new defaults in a later release will not reach it. Prefer `.xprofile` for your own entries.

3. **A GUI: Ignition.** [Ignition](https://flathub.org/apps/io.github.flattool.Ignition) is a small app for adding, removing and editing startup entries. It writes standard XDG autostart files (`~/.config/autostart/*.desktop`), which dwm-tudor starts through `dex`.

   ```bash
   flatpak install flathub io.github.flattool.Ignition
   ```

If `~/.xprofile` seems to be ignored, reinstall so that `/usr/local/bin/dwm-session` is the current version (`sudo make install`), then log out and back in: `grep -c xprofile /usr/local/bin/dwm-session` should print a number above 0.

**GTK :** the installer can set a GTK look for you (see above): **Materia-dark** theme, **Papirus-Dark** icons and the **Bibata-Modern-Ice** cursor. To change the GTK theme, icon theme, cursor theme and font manually, use **`nwg-look`** (installed by the installers) or **`lxappearance`** (install it from your distro's repositories). Launch either one from a terminal as a normal user, not as root. *Materia-dark* is the theme that works best with this setup.

> **Note:** a theme picked with `nwg-look` or `lxappearance` used to be lost at every restart, because `theme-apply.sh` reset the GTK theme to Adwaita each time. Current versions only manage the GTK theme *name* while it is unset or one of the stock Adwaita themes, and they always keep the dark/light preference in sync, so your choice now survives restarts and theme switches. If it still resets (for example with an older `theme-apply.sh`), lock the file: `sudo chattr +i ~/.config/gtk-3.0/settings.ini`. Undo it with `sudo chattr -i ~/.config/gtk-3.0/settings.ini` before changing the GTK theme again.

## Keybindings

Press <kbd>SUPER</kbd> + <kbd>/</kbd> inside dwm for an **interactive keybind viewer** (via rofi). It reads your live `~/.config/dwm-tudor/hotkeys.toml`, so it always shows what is really bound.

To modify the keybinds, edit `~/.config/dwm-tudor/hotkeys.toml` (hot-reloading, no logout needed).

### Essential keybinds

| Keybind | Action |
|---------|--------|
| <kbd>SUPER</kbd> + <kbd>X</kbd> | Open terminal |
| <kbd>SUPER</kbd> + <kbd>R</kbd> | Launch rofi (App Launcher) |
| <kbd>SUPER</kbd> + <kbd>F1</kbd> | Launch dwm Control Center |
| <kbd>SUPER</kbd> + <kbd>F2</kbd> | Launch dwm Wallpaper Picker |
| <kbd>SUPER</kbd> + <kbd>/</kbd> | Keybind viewer |
| <kbd>SUPER</kbd> + <kbd>Q</kbd> | Close window |
| <kbd>SUPER</kbd> + <kbd>J</kbd> / <kbd>K</kbd> | Focus next / previous window |
| <kbd>SUPER</kbd> + <kbd>H</kbd> / <kbd>L</kbd> | Resize master area |
| <kbd>SUPER</kbd> + <kbd>1-6</kbd> | Switch to tag (workspace) |
| <kbd>SUPER</kbd> + <kbd>Shift</kbd> + <kbd>1-6</kbd> | Move window to tag |
| <kbd>SUPER</kbd> + <kbd>T</kbd> / <kbd>F</kbd> / <kbd>M</kbd> | Tile layout / Float layout / Fullscreen |
| <kbd>SUPER</kbd> + <kbd>Space</kbd> | Toggle floating |
| <kbd>SUPER</kbd> + <kbd>Shift</kbd> + <kbd>P</kbd> | Screenshot (Flameshot) |
| <kbd>SUPER</kbd> + <kbd>Ctrl</kbd> + <kbd>Q</kbd> | Power menu |
| <kbd>SUPER</kbd> + <kbd>Shift</kbd> + <kbd>Q</kbd> | Quit dwm |
| <kbd>SUPER</kbd> + <kbd>Ctrl</kbd> + <kbd>L</kbd> | Lock session |

<kbd>SUPER</kbd> + <kbd>B</kbd> opens your default web browser and <kbd>SUPER</kbd> + <kbd>E</kbd> your default file manager, both read from `mimeapps.list`. Change them in Control Center -> Default Apps.

## Configuration

Most of the configuration lives in TOML files in `~/.config/dwm-tudor/`, and changes are applied live (no recompiling, no logout):

| File | What it controls |
|------|------------------|
| `hotkeys.toml` | Keybindings |
| `themes.toml` | Colors and the active theme (dwm, Polybar, rofi, terminal) |
| `window-rules.toml` | Per-application window rules (floating, tags, terminal detection) |

Edit the files in `~/.config/dwm-tudor/`, **not** the copies under `~/.local/share/dwm-tudor/`: those are only the defaults that `make install` ships.

`config.h` holds the compile-time settings. After editing it, rebuild:

```bash
$EDITOR config.h
make && sudo make install
```

> **Note:** `config.def.h` is the clean default template. `config.h` is your personal customization. If `config.h` doesn't exist, `make` will create it from `config.def.h` automatically.

Key things to customize in `config.h`:
- **`refresh_rate`** — set to the highest refresh rate that your monitor supports, or use xrandr.
- **`fonts[]`** — font family and size
- **`autostart[]`** — programs launched on startup
- **`MODKEY`** — modifier key (`Mod4Mask` = Super, `Mod1Mask` = Alt)

`keys[]`, `colors[]` and `rules[]` also exist in `config.h`, but they are superseded by `hotkeys.toml`, `themes.toml` and `window-rules.toml` above.

## Theming

You can change the theme in two ways:

- **Control Center:** <kbd>SUPER</kbd> + <kbd>F1</kbd> → *Appearance* → *Select Theme*
- **By hand:** edit `theme = "..."` in `~/.config/dwm-tudor/themes.toml` and follow the instructions written there.

Changing the theme updates dwm, Polybar, rofi and the terminal. The default theme is **monochrome**. Available themes: `monochrome`, `nord`, `darker-nord`, `dracula`, `gruvbox`, `github-dark`, `catppuccin`, `tokyonight`, `onedark`, `solarized`, `rosepine`, `everforest`, and the light ones `catppuccin-latte`, `gruvbox-light`, `solarized-light`, `rosepine-dawn`, `tokyonight-day`.

`darker-nord` keeps the Nord accent colors on a deeper background (`#1E222A` instead of `#2E3440`). On an existing install, run `sudo make install`: the theme is then added to your `themes.toml` without overwriting your changes, and it shows up in the Control Center.

Every theme has its own rofi theme (`rofi-monochrome`, `rofi-nord`, `rofi-tokyonight`, ...): the same drop-down launcher, in the colors of the active theme. It is chosen by the `rofi_theme` key of each theme in `themes.toml`.

If you want to change the wallpaper, do it from clicking the little image icon on the top bar and if you want to add more wallpapers, put them in `~/Pictures/backgrounds`.

## Troubleshooting

- **Check dependencies:** Control Center → *Quick Actions* → *Run Dependency Check*, or run `scripts/check-deps.sh`. *System Health* in the Control Center does the same check live and can launch the right installer for your distro.
- **After `sudo make install`**, log out and back in, so `dwm-session` (and its environment, e.g. the Qt platform theme) is picked up.
- **An updated script seems to have no effect?** Run `which -a <script>`: a copy in `/usr/local/bin` wins over the one in `~/.local/share/dwm-tudor/scripts/`. Reinstall with `sudo make install`.
- **GTK theme resets after a restart:** see the note in the GTK theming section (`theme-apply.sh` update, or `chattr +i` on `~/.config/gtk-3.0/settings.ini`).
- **Flameshot not working:** open it from rofi or a terminal, right-click its icon in the system tray to enter the configuration menu, and enable "legacy X11 screenshot method (deprecated)".

### Known limitations

- X11 only.

## Credits & License

Built on [suckless dwm](https://dwm.suckless.org/) and forked from Chris Titus Tech's [dwm-titus](https://github.com/ChrisTitusTech/dwm-titus) configuration. dwm is released under the MIT/X Consortium License; see [LICENSE](./LICENSE).
