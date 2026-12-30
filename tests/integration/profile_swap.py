"""A reversible swap for the Documents profile Isaac hardcodes on Windows."""
# cspell:ignore persistentgamedata

import hashlib
import json
import os
import re
import shutil
import stat
from pathlib import Path

MARKER = ".trs-integration"
PROFILE = "Binding of Isaac Repentance+"
PROFILES = {"plus": PROFILE, "rep": "Binding of Isaac Repentance",
            "abp": "Binding of Isaac Afterbirth+"}


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def regular(path):
    info = path.lstat()
    require(not getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT
            and not path.is_symlink(), f"Unexpected link at {path}")
    return path


def digest(path):
    with regular(path).open("rb") as source:
        return hashlib.file_digest(source, "sha256").hexdigest()


def files(root):
    for path in regular(root).iterdir():
        if regular(path).is_dir():
            yield from files(path)
        else:
            yield path


def hashes(root):
    return {str(path.relative_to(root)): digest(path) for path in files(root)}


def write_json(path, value):
    with path.open("x", encoding="utf8") as out:
        json.dump(value, out, indent=2)
        out.flush()
        os.fsync(out.fileno())


class Profile:
    """All directory renames stay on the same volume. No original file is overwritten."""

    def __init__(self, games, root, token, closed, edition="plus"):
        require(re.fullmatch("[0-9a-f]{32}", token), "Invalid test ID")
        self.token = token
        self.run = regular(root / token)
        self.edition = edition
        self.live = regular(games) / PROFILES[edition]
        self.mods = games / "Binding of Isaac Afterbirth+ Mods"
        self.original_mods = games / ("TRS-original-mods-" + token)
        self.original = games / ("TRS-original-" + token)
        self.lease = root / "active.json"
        self.closed = closed
        # Keep test saves local even when Documents is on a different drive.
        self.archive = self.run if games.drive == root.drive else games / ("TRS-tests-" + token)

    def check(self):
        self.closed()
        require(not self.lease.exists(), "Incomplete test. Run with --recover first.")
        require(not self.original.exists() and not (self.live / MARKER).exists(),
                "Unexpected test profile. Do not start Isaac.")
        if self.live.exists():
            regular(self.live)
        if self.edition == "abp":
            require(not self.original_mods.exists() and not (self.mods / MARKER).exists(),
                    "Unexpected Afterbirth+ mod folder")
            if self.mods.exists():
                regular(self.mods)

    def suspend(self, saves):
        self.check()
        before = {"edition": self.edition, "saves": str(saves), "remote": hashes(saves)}
        folders = self.folders()
        for key, live, original in folders:
            before[key] = None
            if live.exists():
                before[key] = hashes(live)
                backup = self.run / (key + "-backup")
                shutil.copytree(live, backup)
                require(before[key] == hashes(backup), "Profile backup mismatch")
        write_json(self.run / "before.json", before)
        self.closed()
        for key, live, original in folders:
            require((hashes(live) if live.exists() else None) == before[key],
                    "Profile changed while copying")
        write_json(self.lease, self.token)
        for key, live, original in folders:
            if before[key] is not None:
                live.rename(original)

    def folders(self):
        folders = [("profile", self.live, self.original)]
        if self.edition == "abp":
            folders.append(("mods", self.mods, self.original_mods))
        return folders

    def install_test_mods(self, source):
        require(self.edition == "abp" and self.lease.read_text() == json.dumps(self.token),
                "Expected an active Afterbirth+ case")
        self.closed()
        require(not self.mods.exists(), "Unexpected Afterbirth+ mods")
        staged = self.archive / "staged-mods"
        shutil.copytree(regular(source), staged)
        (staged / MARKER).write_text(self.token, encoding="ascii")
        staged.rename(self.mods)

    def park(self, name="profile"):
        self.closed()
        live = self.live if name == "profile" else self.mods
        if not live.exists():
            return
        marker = regular(live) / MARKER
        require(marker.is_file() and regular(marker).read_text() == self.token,
                "Unexpected active profile. Refusing to move it.")
        self.archive.mkdir(exist_ok=True)
        regular(self.archive)
        for i in range(100):
            destination = self.archive / (f"offline-{i}" if name == "profile" else f"offline-mods-{i}")
            if not destination.exists():
                live.rename(destination)
                return
        raise RuntimeError("Unexpected number of test profiles")

    def start_case(self, size=(640, 360)):
        self.park()
        before = json.loads(regular(self.run / "before.json").read_text(encoding="utf8"))
        require((self.original.is_dir() or before["profile"] is None)
                and self.lease.read_text() == json.dumps(self.token),
                "Missing suspended profile")
        if self.edition == "abp":
            self.park("mods")
        staged = self.archive / "staged"
        staged.mkdir(parents=True)
        (staged / MARKER).write_text(self.token, encoding="ascii")
        for slot in (1, 2, 3):
            shutil.copyfile(self.run / "slot.dat", staged / f"persistentgamedata{slot}.dat")
        (staged / "options.ini").write_text(
            "[Options]\nSteamCloud=0\nEnableMods=1\nEnableDebugConsole=0\n"
            "PauseOnFocusLost=0\nFullscreen=0\nUseExclusiveFullscreen=0\n"
            f"WindowWidth={size[0]}\nWindowHeight={size[1]}\nVSync=1\nLanguage=0\n"
            "MusicEnabled=0\nMusicVolume=0.0000\nSFXVolume=0.0000\n"
            "RumbleEnabled=0\nMouseControl=0\nEnableEpicOverlay=0\n",
            encoding="ascii")
        staged.rename(self.live)

    def restore(self):
        self.closed()
        require(json.loads(regular(self.lease).read_text()) == self.token, "Wrong test ID")
        before = json.loads(regular(self.run / "before.json").read_text(encoding="utf8"))
        require(before.get("edition", "plus") == self.edition, "Wrong profile edition")
        for key, live, original in self.folders():
            if original.exists():
                require(hashes(original) == before[key], "Suspended profile changed")
                self.park(key)
                original.rename(live)
            elif before[key] is None:
                self.park(key)
            require((hashes(live) if live.exists() else None) == before[key],
                    "Original profile mismatch")
        self.lease.rename(self.run / "restored.json")
        require(hashes(Path(before["saves"])) == before["remote"],
                "Profile restored, but the source save directory changed during the test")
        print("Verified original profile and source saves.", flush=True)
