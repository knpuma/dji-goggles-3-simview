"""Unlock the enrolled SimView updates keychain inside an unlocked macOS login."""
import ctypes
import os
from pathlib import Path
import subprocess
import sys


security = ctypes.CDLL("/System/Library/Frameworks/Security.framework/Security")
security.SecKeychainSetUserInteractionAllowed(False)


def keychain(path):
    ref = ctypes.c_void_p()
    state = ctypes.c_uint32()
    if (security.SecKeychainOpen(os.fsencode(path), ctypes.byref(ref)) != 0
            or security.SecKeychainGetStatus(ref, ctypes.byref(state)) != 0):
        sys.exit(f"Cannot open the signing keychain configuration at {path}.")
    return ref, bool(state.value & 1)


updates, unlocked = keychain(sys.argv[1])
if not unlocked:
    login_path = Path.home() / "Library/Keychains/login.keychain-db"
    if not keychain(login_path)[1]:
        sys.exit("Unlock your macOS login keychain before building SimView.")
    account = "io.github.knpuma.goggles3simview"
    # Only the project credential passes through this pipe. Keep it out of
    # shell arguments, build logs, and the packaged application.
    result = subprocess.run(
        ["/usr/bin/security", "find-generic-password", "-s", account + ".signing-keychain",
         "-a", account, "-w", str(login_path)],
        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
    )
    if result.returncode:
        sys.exit("The SimView signing credential is unavailable in the login keychain.")
    password = result.stdout.rstrip(b"\n")
    if security.SecKeychainUnlock(updates, len(password), password, True) != 0:
        sys.exit("The enrolled credential could not unlock the SimView updates keychain.")
