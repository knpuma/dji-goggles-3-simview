# Third-party notices

SimView's USB transport statically links [libusb](https://libusb.info/), version
1.0.30, under the GNU Lesser General Public License, version 2.1 or later.
The SimView source that calls libusb is original project code and remains under
the MIT License in `LICENSE`. The libusb source and corresponding license are
available from the libusb project and Homebrew's `libusb` formula.

The macOS system frameworks used by SimView (IOKit, CoreFoundation and
Security) are provided by Apple and are not redistributed by this project.

## Goggles-side receiver

SimView also distributes a separate receiver payload that it installs into the
DJI Goggles 3 on first use. The installer and the macOS sender are original
SimView code under `LICENSE`; the goggles-side files retain their own license
and attribution and are not relicensed as MIT. See
`ThirdParty/Receiver/README.md`, `ThirdParty/Receiver/AGPL-3.0.txt`,
`ThirdParty/Receiver/NOTICE` and `ThirdParty/Receiver/THIRD_PARTY.md`.

The payload is built from the pinned natartos / Eyepiece sources identified in
that notice. It is installed only after the goggles model and each file hash
have been checked. The receiver is a separate process on the goggles.
