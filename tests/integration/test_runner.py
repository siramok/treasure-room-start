"""Exercise the runner against temporary files without opening Isaac or Steam."""
# cspell:ignore persistentgamedata IHDR testmods appmanifest dlcappid

import json
import struct
import tempfile
import unittest
from pathlib import Path

from gallery import SCREENS, frames, write_gallery
from profile_swap import MARKER, Profile, hashes
from run import inject, installed_edition, metrics, room_cases, verify_restart, verify_resume


class ProfileTests(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        root = Path(scratch.name)
        self.remote = root / "remote"
        self.remote.mkdir()
        (self.remote / "source.dat").write_bytes(b"source")
        self.games = root / "games"
        self.games.mkdir()
        token = "a" * 32
        (root / token).mkdir()
        self.profile = p = Profile(self.games, root, token, lambda: None)
        (p.run / "slot.dat").write_bytes(b"copy")
        p.live.mkdir()
        (p.live / "options.ini").write_text("SteamCloud=1")
        (p.live / "nested").mkdir()
        (p.live / "nested/save").write_bytes(b"original")
        self.before = hashes(p.live)

    def test_multiple_cases_cannot_modify_original_or_source(self):
        p = self.profile
        p.suspend(self.remote)
        for i in range(2):
            p.start_case()
            self.assertEqual((p.live / MARKER).read_text(), p.token)
            self.assertIn("SteamCloud=0", (p.live / "options.ini").read_text())
            slot = p.live / "persistentgamedata2.dat"
            self.assertEqual(slot.read_bytes(), b"copy")
            slot.write_bytes(bytes([i]))
        p.restore()
        self.assertEqual(hashes(p.live), self.before)
        self.assertEqual(hashes(p.run / "profile-backup"), self.before)
        self.assertFalse(p.lease.exists())
        self.assertEqual((self.remote / "source.dat").read_bytes(), b"source")

    def test_recover_before_first_case(self):
        p = self.profile
        p.suspend(self.remote)
        recovered = Profile(self.games, p.run.parent, json.loads(p.lease.read_text()), lambda: None)
        recovered.restore()
        self.assertEqual(hashes(p.live), self.before)

    def test_missing_older_profile_is_restored_to_absent(self):
        p = Profile(self.games, self.profile.run.parent, self.profile.token, lambda: None, "rep")
        p.suspend(self.remote)
        p.start_case()
        self.assertTrue((p.live / MARKER).is_file())
        p.restore()
        self.assertFalse(p.live.exists())
        self.assertEqual(hashes(self.profile.live), self.before)

    def test_legacy_mods_and_profile_recover_together(self):
        p = Profile(self.games, self.profile.run.parent, self.profile.token, lambda: None, "abp")
        p.mods.mkdir()
        (p.mods / "prior.lua").write_text("original")
        candidate = p.run / "testmods"
        candidate.mkdir()
        (candidate / "main.lua").write_text("test")
        original = hashes(p.mods)
        p.suspend(self.remote)
        for _ in range(2):
            p.start_case()
            p.install_test_mods(candidate)
            self.assertFalse((p.mods / "prior.lua").exists())
            self.assertTrue((p.mods / MARKER).is_file())
        p.restore()
        self.assertEqual(hashes(p.mods), original)
        self.assertFalse(p.live.exists())

    def test_steam_edition_and_files_must_agree(self):
        game = self.games / "common" / "Isaac"
        packed = game / "resources" / "packed"
        packed.mkdir(parents=True)
        manifest = self.games / "appmanifest_250900.acf"
        base = '"StateFlags" "4" "dlcappid" "570660"'
        manifest.write_text(base)
        self.assertEqual(installed_edition(game), "abp")
        (packed / "repentance.a").touch()
        with self.assertRaisesRegex(RuntimeError, "disagree"):
            installed_edition(game)
        rep = base + ' "dlcappid" "1426300"'
        manifest.write_text(rep)
        self.assertEqual(installed_edition(game), "rep")
        manifest.write_text(rep + ' "dlcappid" "3353470"')
        self.assertEqual(installed_edition(game), "plus")

    def test_refuse_foreign_or_unmarked_profile(self):
        p = self.profile
        p.suspend(self.remote)
        p.live.mkdir()
        for marker in (None, "foreign"):
            if marker:
                (p.live / MARKER).write_text(marker)
            with self.assertRaisesRegex(RuntimeError, "Refusing to move"):
                p.restore()
            self.assertEqual(hashes(p.original), self.before)
            self.assertTrue(p.lease.is_file())

    def test_refuse_changed_original(self):
        p = self.profile
        p.suspend(self.remote)
        p.start_case()
        (p.original / "options.ini").write_text("modified externally")
        with self.assertRaisesRegex(RuntimeError, "Suspended profile changed"):
            p.restore()
        self.assertTrue(p.lease.is_file())
        self.assertEqual(hashes(p.run / "profile-backup"), self.before)

    def test_source_changes_are_reported_after_restore(self):
        p = self.profile
        p.suspend(self.remote)
        p.start_case()
        (self.remote / "source.dat").write_bytes(b"external edit")
        with self.assertRaisesRegex(RuntimeError, "source save directory changed"):
            p.restore()
        self.assertEqual(hashes(p.live), self.before)
        self.assertEqual((self.remote / "source.dat").read_bytes(), b"external edit")

    def test_refuse_second_run_and_busy_game(self):
        p = self.profile
        p.suspend(self.remote)
        with self.assertRaisesRegex(RuntimeError, "Incomplete test"):
            p.check()
        def busy():
            raise RuntimeError("Isaac running")
        p.closed = busy
        with self.assertRaisesRegex(RuntimeError, "Isaac running"):
            p.start_case()
        self.assertFalse(p.live.exists())


class EvidenceTests(unittest.TestCase):
    def test_restart_requires_black_interval_and_gradual_reveal(self):
        # cspell:ignoreRegExp /en-(hold|release|reveal)[a-i]/
        lines = ["CHECK exit save=false R=true", "CHECK RESTART REVEAL",
                 "FADE en-holda 255", "FADE en-holdd 130", "FADE en-holdf 25",
                 "FADE en-releaseb 0", "FADE en-releasec 0", "FADE en-released 0"]
        lines.extend(f"FADE en-reveal{letter} {i*30}" for i, letter in enumerate("abcdefghi"))
        verify_restart(lines, False)
        verify_restart(lines + ["FADE en-releaseg 245", "CANCEL RESTART"], True)
        for bad in ("FADE en-holda 0", "FADE en-releasec 200", "FADE en-reveala 255"):
            with self.assertRaises(RuntimeError):
                verify_restart(lines + [bad], False)

    def test_gallery_rejects_duplicate_and_cropped_frames(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            paths = [root / f"en-{name}.png" for name in SCREENS]
            # Header-only fixtures. The real captures are encoded by System.Drawing.
            header = b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR"
            for path in paths:
                path.write_bytes(header + struct.pack(">II", 640, 360))
            with self.assertRaisesRegex(RuntimeError, "Duplicate"):
                frames(root, "en")
            for i, path in enumerate(paths):
                path.write_bytes(path.read_bytes() + bytes([i]))
            paths[0].write_bytes(header + struct.pack(">II", 426, 240))
            with self.assertRaisesRegex(RuntimeError, "cropped"):
                frames(root, "en")
            paths[0].write_bytes(header + struct.pack(">II", 640, 360))
            page = write_gallery(root, ["en"]).read_text(encoding="utf8")
            self.assertEqual(page.count("data:image/png;base64,"), 6)
            self.assertNotIn(str(root), page)
            for i, path in enumerate(paths):
                path.write_bytes(header + struct.pack(">II", 3840, 1080) + bytes([i]))
            self.assertEqual(frames(root, "en", (3840, 1080)), paths)
            with self.assertRaisesRegex(RuntimeError, "cropped"):
                frames(root, "en", (1920, 1080))

    def test_continue_requires_same_run_and_new_process(self):
        first = ["PID 11", "SNAP state", "RESUMED", "SNAP state"]
        verify_resume([first, ["PID 12", "RESUMED", "SNAP state"]])
        for invalid in (["PID 11", "RESUMED", "SNAP state"],
                        ["PID 12", "RESUMED", "SNAP changed"],
                        ["PID 12", "SNAP state"]):
            with self.assertRaises(RuntimeError):
                verify_resume([first, invalid])

    def test_benchmark_requires_real_floor_count(self):
        with self.assertRaisesRegex(RuntimeError, "120 floors"):
            metrics(["BENCH levels=119 attempts=120"], 1)

    def test_relaunch_cannot_substitute_for_same_session_continue(self):
        with self.assertRaisesRegex(RuntimeError, "three identical"):
            verify_resume([["PID 1", "SNAP state", "RESUMED"],
                           ["PID 2", "RESUMED", "SNAP state", "SNAP state"]])

    def test_hooks_fail_closed_on_unknown_bundle(self):
        with self.assertRaisesRegex(RuntimeError, "Update the test hook"):
            inject("return {}", "languages")

    def test_relocation_rooms_match_edition(self):
        self.assertEqual(set(room_cases("abp")), {"treasure", "shop", "secret", "curse", "sacrifice", "dice",
                                                 "library", "clean", "dirty", "miniboss"})
        self.assertIn("planetarium", room_cases("rep"))
        self.assertIn("treasure", room_cases("plus"))

    def test_instrumented_builds_keep_both_edition_paths(self):
        bundle = Path(__file__).resolve().parents[2] / "mod/main.lua"
        if not bundle.is_file():
            self.skipTest("Build the mod first to check the private test hooks")
        source = bundle.read_text(encoding="utf8")
        for case in ("shop", "entrances"):
            legacy = inject(source, case, "abp")
            self.assertIn("function ____exports.testFloor", legacy)
            self.assertNotIn("TRS_TEST_RUN = self", legacy)
        for case in ("benchmark", "latency", "mechanics", "entrances", "languages"):
            self.assertIn("TRS_TEST_RUN = self", inject(source, case))


if __name__ == "__main__":
    unittest.main()
