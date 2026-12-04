# Goggles-side receiver payload

SimView includes a separately licensed payload for the receiver that runs on a
DJI Goggles 3. SimView's macOS sender, UI and installer are original project
code. The payload is not relicensed under the root MIT license.

The payload artifacts are:

- `eyepiece_bridge` — H.264 receiver and display output.
- `natartos_loader.so` — loader used by the goggles service.
- `hook_overlay.so`, `hook_menu.so`, `mod_zuim_eyepiece.so` — receiver modules.
- `inject.sh` and `natartos_watchdog.sh` — lifecycle and recovery helpers.

These files are the compatible build already used by the reference project;
they are not presented as newly written SimView receiver code. Their
corresponding upstream source and build provenance are documented here:

- Source project: <https://github.com/grom-labs/natartos/tree/f51ba1d>
- Reference installer: <https://github.com/AndriiShramko/shramko-goggles-link>
- Reference receiver build notes: <https://github.com/AndriiShramko/shramko-goggles-link/tree/main/goggles-mods>
- License and notices: `AGPL-3.0.txt`, `NOTICE` and `THIRD_PARTY.md` in this directory.

The SimView installer verifies the SHA-256 values from the bundled manifest,
writes the payload atomically over ADB, enables the receiver modules and starts
the bridge. It does not install a boot hook. Stopping SimView restores the
stock goggles UI; the receiver files remain available for the next session and
can be removed by a future uninstall action.
