# Third-party projects and licenses

This payload preserves the provenance and licenses of the compatible receiver
build. SimView does not claim the goggles-side binaries as original MIT code.
The upstream source commit and the reference build notes are pinned below.

| Project | Author | License | Role | Commit |
|---|---|---|---|---|
| [goggles-bridge](https://github.com/Ammaar-Alam/goggles-bridge) | Ammaar-Alam | GPL-3.0 | Path A: PC screen into Integra / Goggles 2 over USB. Encoder front end for path B | `b307f4d` |
| [toolya](https://github.com/grom-labs/toolya) | grom-labs | AGPL-3.0 | Goggles 3: enabling ADB over DUML (enable plan) | `62ad6ab` |
| [natartos](https://github.com/grom-labs/natartos) | grom-labs | AGPL-3.0 | Goggles 3: mods in `/vendor`, overlay | `f51ba1d` |
| Eyepiece (natartos PR #5) | zuim | AGPL-3.0 | Goggles 3: receiver in the goggles and the EP protocol | branch `f51ba1d` |
| [dji-goggles3-pc-display](https://github.com/suhocki/dji-goggles3-pc-display) | suhocki | MIT | Encoder lessons (macOS Eyepiece sender), reference H.264 settings; no code bundled | - |
| [dji_protocol](https://github.com/samuelsadok/dji_protocol) | samuelsadok | (no license file upstream) | Documentation of DJI protocols only; no code bundled | - |
| [ffmpeg](https://ffmpeg.org/) | FFmpeg developers | GPL (build-dependent) | Reference project only; no ffmpeg binary bundled by SimView | - |
| [Android Platform-Tools (adb)](https://developer.android.com/tools/releases/platform-tools) | Google | Apache-2.0 / included notices | Arm64 `adb` bundled in the app so no separate installation is needed | `37.0.1` |

The goggles-side payload is distributed under the applicable GPL-3.0 and
AGPL-3.0 terms shown above. The SimView macOS sender, UI and installer are a
separate original work under the repository root MIT license; this file does
not relicense that payload or change the root project license. The pinned
source/build provenance is available from the links in this table and the
receiver build notes.

Not affiliated with or endorsed by DJI. See [NOTICE](NOTICE).
