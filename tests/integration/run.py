"""Run real Repentance+ integration cases on an isolated Windows desktop."""
# cspell:ignore creationflags IMAGENAME libraryfolders modconfig tasklist NBLCK nologo persistentgamedata appmanifest dlcappid
# cspell:ignore dbghelp eossdk libogg libtheora libtheoraplayer libvorbis msvcp msvcr openal vccorlib

import argparse
import ctypes
import json
import os
import re
import shutil
import statistics
import subprocess
import sys
import uuid
from pathlib import Path

from gallery import LOCALES, SHOWCASE, frames, write_gallery
from profile_swap import PROFILES, Profile, digest, files, regular, require, write_json

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
MOD = "trs_integration"
MCM = "mod config menu_3701683951"
GAME = "The Binding of Isaac Rebirth"
EFFECTS = ("Darkness", "Lost", "Unknown", "Maze")
RESTARTS = ("restart-trs", "restart-progress")
PROBES = ("dice-xl", *RESTARTS, "filters", *EFFECTS)
CASES = ("smoke", "curse", "sacrifice", "mechanics", "benchmark", "languages")
LANGUAGES = tuple(LOCALES)
ROOMS = {"dice": 21, "clean": 18, "dirty": 19, "miniboss": 6, "secret": 7,
         "planetarium": 24, "library": 12, "shop": 2, "treasure": 1}
ABP_ROOMS = {"shop": 2, "treasure": 4, "curse": 10, "sacrifice": 13, "library": 12,
             "dice": 21, "clean": 18, "dirty": 19, "miniboss": 6, "secret": 7}


def room_cases(edition, xl=False):
    if xl:
        return {**ROOMS, 'curse': 10, 'sacrifice': 13}
    return ABP_ROOMS if edition == "abp" else ROOMS


def folder(number):
    buf = ctypes.create_unicode_buffer(32768)
    require(ctypes.windll.shell32.SHGetFolderPathW(None, number, None, 0, buf) == 0,
            "Cannot find Windows profile folders")
    return Path(buf.value)


def closed():
    output = subprocess.check_output(
        [str(Path(os.environ["SystemRoot"]) / "System32/tasklist.exe"),
         "/FI", "IMAGENAME eq isaac-ng.exe", "/FO", "CSV", "/NH"],
        creationflags=subprocess.CREATE_NO_WINDOW)
    require(b"isaac-ng.exe" not in output.lower(), "Close Isaac before testing or recovering.")


def installed_edition(game):
    manifest = regular(game.parent.parent / "appmanifest_250900.acf").read_text(encoding="utf8")
    require(re.search(r'"StateFlags"\s+"4"', manifest), "Wait for Steam to finish updating Isaac")
    dlc = set(re.findall(r'"dlcappid"\s+"(\d+)"', manifest, re.IGNORECASE))
    require("570660" in dlc, "Afterbirth+ or newer is required")
    require(("1426300" in dlc) == (game / "resources/packed/repentance.a").is_file(),
            "Steam and resource files disagree about the active edition")
    return "plus" if "3353470" in dlc else "rep" if "1426300" in dlc else "abp"


def discover(args):
    import winreg
    steam = args.steam
    if not steam:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Valve\Steam") as key:
            steam = Path(winreg.QueryValueEx(key, "SteamPath")[0])
    game = args.game
    if not game:
        libraries = [steam]
        vdf = steam / "steamapps/libraryfolders.vdf"
        if vdf.exists():
            libraries += [Path(s.replace("\\\\", "\\")) for s in
                          re.findall(r'"path"\s+"([^"]+)"', vdf.read_text(encoding="utf8"))]
        paths = {p / "steamapps/common" / GAME for p in libraries}
        installed = [p for p in paths if (p / "isaac-ng.exe").is_file()]
        require(len(installed) == 1, "Specify the Isaac installation with --game PATH")
        game = installed[0]
    menu = args.mcm or game / "mods" / MCM
    require(installed_edition(game) == args.edition, "Steam edition differs from --edition")
    require((menu / "main.lua").is_file(), "Install Mod Config Menu Impure or use --mcm PATH")
    save = args.save
    if not save:
        prefix = {"plus": "rep+", "rep": "rep_", "abp": "abp_"}[args.edition]
        slots = list((steam / "userdata").glob(
            f"*/250900/remote/{prefix}persistentgamedata{args.slot}.dat"))
        require(len(slots) == 1, "Specify the source save with --save FILE")
        save = slots[0]
    require(regular(save).stat().st_size > 0, "Missing source save")
    return regular(game), regular(menu), save.absolute()


def stage(run, game, menu, save):
    """Use a fresh game directory and cache only a separate copy of read-only resources."""
    target = run / "game"
    target.mkdir()
    for name in ("isaac-ng.exe", "curl-ca-bundle.crt", "crash_uploader.exe"):
        if name != "isaac-ng.exe" and not (game / name).exists():
            continue
        shutil.copyfile(regular(game / name), target / name)
    for src in game.glob("*.dll"):
        # Do not load script extenders, overlays or DLLs left by other mods.
        if src.name.lower() in {
            "dbghelp.dll", "eossdk-win32-shipping.dll", "libcurl.dll", "libogg.dll",
            "libtheora.dll", "libtheoraplayer.dll", "libvorbis.dll", "lua5.3.3f.dll",
            "lua5.3.3r.dll", "lua51.dll", "msvcp100.dll", "msvcp110.dll",
            "msvcr100.dll", "msvcr110.dll", "openal32.dll", "steam_api.dll",
            "vccorlib110.dll",
        }:
            shutil.copyfile(regular(src), target / src.name)
    (target / "steam_appid.txt").write_text("250900", encoding="ascii")
    cache = run.parent / "resources"
    cache.mkdir(exist_ok=True)
    regular(cache)
    resources = game / "resources"
    for src in files(resources):
        key = digest(src)
        cached = cache / key
        if not cached.exists():
            tmp = cache / (key + "." + run.name)
            shutil.copyfile(src, tmp)
            require(digest(tmp) == key, "Resource changed during copy")
            tmp.rename(cached)
        else:
            require(digest(cached) == key, "Cached resource changed")
        out = target / "resources" / src.relative_to(resources)
        out.parent.mkdir(exist_ok=True, parents=True)
        os.link(cached, out)  # Never link a file in the user's actual game.

    # Steam can populate empty mod folders during boot. Preserve Workshop IDs and
    # timestamps so the engine sees installed, disabled subscriptions in the clone.
    for entry in ((game / "mods").iterdir() if (game / "mods").is_dir() else []):
        metadata = entry / "metadata.xml"
        if entry.name.lower() in (MCM, MOD) or not metadata.is_file():
            continue
        regular(entry)
        stub = target / "mods" / entry.name
        stub.mkdir(parents=True)
        shutil.copy2(regular(metadata), stub / "metadata.xml")
        (stub / "disable.it").touch()
    mcm = target / "mods" / MCM
    mcm.mkdir(parents=True)
    for name in ("scripts", "resources"):
        for src in files(menu / name):
            dest = mcm / src.relative_to(menu)
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(src, dest)
    for name in ("metadata.xml", "main.lua"):
        shutil.copyfile(regular(menu / name), mcm / name)
    mod = target / "mods" / MOD
    mod.mkdir()
    (mod / "metadata.xml").write_text(
        f"<metadata><name>TRS tests</name><directory>{MOD}</directory></metadata>")
    for path in HERE.glob("*.lua"):
        shutil.copyfile(path, mod / path.name)
    shutil.copyfile(save, run / "slot.dat")
    require(digest(save) == digest(run / "slot.dat"), "Source save changed during copy")
    csc = Path(os.environ["SystemRoot"]) / "Microsoft.NET/Framework64/v4.0.30319/csc.exe"
    subprocess.run([csc, "/nologo", "/target:exe", f"/out:{run / 'HiddenIsaac.exe'}",
                    "/reference:System.Drawing.dll", HERE / "HiddenIsaac.cs",
                    HERE / "Screenshots.cs"], check=True)
    return mod


def enable_screenshots(run, mod):
    """Expose cursor selection only in the disposable MCM instance."""
    script = mod.parent / MCM / "scripts/modconfig.lua"
    source = script.read_text(encoding="utf-8-sig")
    anchor = "function MCM.OpenConfigMenu()"
    require(source.count(anchor) == 1, "Update the MCM screenshot hook")
    hook = """
function MCM.TRSSelectPage(page, option)
    MCM.LeaveOptions()
    configMenuPositionCursorCategory = assert(MCM.GetCategoryIDByName("TR Start"))
    configMenuPositionCursorSubcategory = assert(MCM.GetSubcategoryIDByName("TR Start", page))
    configMenuPositionFirstSubcategory = math.min(3, math.max(1, configMenuPositionCursorSubcategory - 1))
    configMenuPositionCursorOption = 1
    optionsCurrentOffset = 0
    MCM.UpdateCurrentVars()
    MCM.EnterSubcategory()
    MCM.EnterOptions()
    assert(configMenuInOptions, "MCM would leave this page dimmed: "..page)
    if option then configMenuPositionCursorOption = option end
    MCM.UpdateCurrentVars()
end
"""
    script.write_text(source.replace(anchor, hook + anchor), encoding="utf8", newline="\n")
    (run / "screenshots").mkdir()


def inject(source, case, edition="plus"):
    """Only the disposable stage-test copy needs access to compiled module internals."""
    def change(old, new):
        nonlocal source
        require(source.count(old) == 1, f"Update the test hook for {old}")
        source = source.replace(old, new)

    if edition == "abp":
        # Exercise the actual AB+ floor check, including its search result and safety gates.
        hook = "function ____exports.initAfterbirth(self)"
        change(hook, """function ____exports.testFloor(self, rooms)
    local search = __TS__New(Search, rooms, nil, nil, 0)
    return complete(nil, search) and lastSearch.moved
end
""" + hook)
    else:
        start = "function StartNewRun.prototype.postGameStarted(self, continued)"
        change(start, start + "\n    TRS_TEST_RUN = self")
        # Both editions check seeded runs. Scope overrides to the Repentance feature.
        if case in ("benchmark", "baseline", "latency", "classic", "entrances"):
            before, marker, body = source.partition(start)
            custom = "= game:GetSeeds():IsCustomRun()"
            flag = "TRS_BENCH" if case in ("benchmark", "baseline") else "TRS_SAMPLE"
            require(body.count(custom) == 1, "Update the seeded run test hook")
            source = before + marker + body.replace(custom, f"= not {flag} and game:GetSeeds():IsCustomRun()")
    if case == "mechanics":
        hook = "function ____exports.relocateTreasure(self, level, door, rooms, requested, legacy)"
        change(hook, "TRS_TEST_PRIORITY = SWAPPABLE\n" + hook)
        hook = "function ____exports.moveTreasure(self, requested)"
        change(hook, hook + """
    local game = TRS_LAYOUT or game
    local getDoors = TRS_LAYOUT and TRS_LAYOUT.doors or getDoors
    local getRoomsInsideGrid = TRS_LAYOUT and TRS_LAYOUT.rooms or getRoomsInsideGrid""")
    elif case == "languages":
        # The engine exposes a read-only option. Substitute only the value at
        # the language boundary in this test copy, never in a production build.
        lang = "function ____exports.gameLanguage(self)"
        change(lang, lang + "\n    if TRS_PHASE then return TRS_PHASE end")
    elif case == "entrances" and edition != "abp":
        change("local plus = isRepentancePlus(nil)",
               "local plus = not TRS_BASE and isRepentancePlus(nil)")
    elif case in ("benchmark", "baseline"):
        check = "function ____exports.checkFloor(self, check)"
        change(check, check + """
    if TRS_BENCH then
        TRS_BENCH.n = check.attempts
        check.roomsOK = check.attempts >= TRS_BENCH.cap
    end""")
    prefix, sep, _ = source.rpartition("return ____entry")
    require(sep and "local ____entry = " in prefix, "Cannot find the compiled entry point")
    return prefix + (HERE / "exports.lua").read_text(encoding="utf8")


def legacy_config(room):
    # A pre-2.0 configuration has neither the new enabled flag nor a search result.
    config = {"__TSTL_CLASS": "Config", "enableLevelCurses": False,
              "enableTreasureRoomType": False, f"enable{room}RoomType": True}
    return {"modConfigMenu": {"persistent": {"config": config}}}


def session(profile, mod, case, scenario, mode):
    run = profile.run
    name = f"{case}-{scenario}"
    print(f"  {name}", flush=True)
    path = profile.live / "log.txt"
    require(not path.exists(), f"Unexpected log before {name}")
    setup = f'TRS_CASE="{case}"\nTRS_PHASE="{scenario}"\nTRS_EDITION="{profile.edition}"\n'
    if case in PROBES:
        setup += "TRS_PROBE=true\n"
    if (run / "trace-menu").exists():
        setup += "TRS_TRACE=true\n"
    if (run / "controlled").exists():
        setup += "TRS_CONTROLLED=true\n"
    if (run / "xl-fixture").exists():
        setup += "TRS_XL_FIXTURE=true\n"
    if (run / "diagnostics").exists():
        setup += "TRS_DIAGNOSTICS=true\n"
    if (run / "xl").exists():
        setup += "TRS_XL=true\n"
    rooms = room_cases(profile.edition, (profile.run / "xl").exists())
    if case in rooms:
        setup += f"TRS_ROOM={rooms[case]}\n"
        if scenario == "relaunch":
            prior = (run / f"{case}-start.txt").read_text()
            match = re.search(r"^SNAP \S+ (\d+)=\S+ (\d+)=(\d+)\.", prior, re.MULTILINE)
            require(match, "Missing original room indices")
            setup += "TRS_NEAR=%s\nTRS_FAR=%s\nTRS_SOURCE=%s\n" % match.groups()
    if scenario == "inside":
        prior = (run / "sacrifice-relaunch.txt").read_text()
        state = re.search(r"^INSIDE (\d+) (\d+) (\d+) (\d+)$", prior, re.MULTILINE)
        require(state, "Missing sacrifice save after three hits")
        setup += "TRS_INSIDE={seed=%s,floor=%s,index=%s,hp=%s}\n" % state.groups()
    (mod / "main.lua").write_text(setup + 'require("suite")\n', encoding="ascii")
    log = run / (name + ".txt")
    with log.open("xb") as out:
        process = subprocess.Popen([run / "HiddenIsaac.exe", mode, run.name, profile.edition],
                                   creationflags=subprocess.CREATE_NO_WINDOW, stdout=out,
                                   stderr=subprocess.STDOUT)
        try:
            result = process.wait(timeout=290)
        except BaseException:
            (run / "stop").touch()
            process.wait(timeout=35)
            raise
    if path.exists():
        path.rename(profile.live / (name + ".log"))
    output = log.read_text(encoding="utf8", errors="replace").splitlines()
    unexpected = [p.name for p in mod.parent.iterdir() if p.is_dir()
                  and p.name.lower() not in (MCM, MOD) and not (p / "disable.it").exists()]
    require(not unexpected, f"Other active mods in sandbox: {unexpected}")
    require(result == 0 and output and output[-1] in ("SAVED", "PASS"),
            f"{name} failed. See {log}\n" + "\n".join(output[-4:]))
    return output


def verify_restart(lines, progress):
    # cspell:ignoreRegExp /en-(hold|release|reveal)[a-i]/
    # Sampled peak channel values from the verified client area. A quick
    # match cannot establish coverage of the extended search.
    peaks = {name: int(value) for line in lines if line.startswith("FADE ")
             for _, name, value in [line.split()]}
    require("CHECK exit save=false R=true" in lines and "CHECK RESTART REVEAL" in lines,
            "No extended R restart observed")
    require(peaks["en-holda"] > peaks["en-holdd"] > peaks["en-holdf"],
            "Missing gradual fade out")
    require(peaks["en-releaseb"] == peaks["en-releasec"] == 0,
            "Expected black during restart search. Check for a quick match.")
    if progress:
        require(peaks["en-releaseg"] > 0 and "CANCEL RESTART" in lines,
                "Missing visible cancellation prompt")
    else:
        require(peaks["en-released"] == 0, "Unexpected loading animation or HUD")
    reveal = [value for name, value in peaks.items() if name.startswith("en-reveal")]
    require(len(reveal) == 9 and reveal[0] < reveal[2] <= reveal[-1],
            "Missing gradual fade into the new room")


def verify_resume(logs):
    snapshots = [[line for line in session if line.startswith("SNAP ")] for session in logs]
    require([len(s) for s in snapshots] == [2, 1] and len(set(snapshots[0] + snapshots[1])) == 1,
            "Expected three identical room, door, seed and player snapshots")
    require(logs[0].count("RESUMED") == 1 and logs[1].count("RESUMED") == 1,
            "Missing native Continue callback")
    require(logs[0][0].startswith("PID ") and logs[1][0].startswith("PID ")
            and logs[0][0] != logs[1][0], "Missing process restart")


def metrics(lines, trials):
    rows = [dict(re.findall(r"(\w+)=(\d+)", line)) for line in lines
            if line.startswith("BENCH ")]
    require(len(rows) == trials, "Missing benchmark results")
    require(all(int(r["levels"]) == int(r["attempts"]) == 120 for r in rows),
            "Benchmark did not generate 120 floors in every trial")
    mean = statistics.mean(int(r["ms"]) for r in rows)
    render = statistics.mean(int(r["p95render"]) for r in rows)
    command = sum(int(r["command"]) for r in rows)
    active = sum(int(r["active"]) for r in rows)
    matcher = next(s for s in lines if s.startswith("MATCHER "))
    print(f"  {mean:.1f} ms per 120 rerolls, {120000/mean:.1f} rerolls/s, "
          f"mean p95 render gap {render:.1f} ms")
    print(f"  Commands took {command} of {active} active ms. {matcher}")
    return {"mean_ms": mean, "mean_p95_render_ms": render, "trials": rows,
            "command_ms": command, "active_ms": active, "matcher": matcher}


def run_case(profile, mod, case, bundle, args, language=0):
    profile.start_case(args.size)
    if profile.edition == "abp":
        profile.install_test_mods(mod.parent)
        mod = profile.mods / MOD
    data = profile.run / "game/data"
    if data.exists():
        data.rename(profile.run / f"data-before-{case}-{language}")
    slot = data / MOD
    slot.mkdir(parents=True)
    room = {"smoke": "Shop", "curse": "Curse", "sacrifice": "Sacrifice",
            "showcase": "Planetarium", "coop": "Shop" if language == "after" else "Bedroom"
            }.get(case, "Treasure")
    rooms = room_cases(profile.edition, (profile.run / "xl").exists())
    if profile.edition == "abp" and (case in rooms or case in ("entrances", "abp-fixtures")):
        write_json(mod / "save1.dat", {"trsLegacy": {"config": {
            "enableTreasureRoomType": False, "enableLevelCurses": True}}})
    elif case == "abp-search":
        write_json(mod / "save1.dat", {"trsLegacy": {"config": {
            "enableTreasureRoomType": False, "enableBedroomRoomType": True,
            "enableLevelCurses": True, "enableLevelCurseDarkness": True,
            "showSearchText": True}}})
    else:
        preferences = legacy_config(room)
        config = preferences["modConfigMenu"]["persistent"]["config"]
        if case == "smoke":
            # Upgrade from a 2.0.1 save with progress explicitly enabled.
            config["showSearchProgress"] = True
            config["extendedSearch"] = False  # Retired preference must not truncate searches.
        if case in ("curse", "sacrifice", "dice-xl", "showcase"):
            config["enableRoomSwaps"] = True
        if case == "dice-xl":
            config.update(enableTreasureRoomType=False, enableDiceRoomType=True,
                          enableLevelCurses=True, enableLevelCurseLabyrinth=True)
        if case in EFFECTS:
            config.update(enableLevelCurses=True)
            config["enableLevelCurse" + case] = True
        if case == "filters":
            config.update(enableTreasureRoomType=False, enablePlanetariumRoomType=True,
                          enableLevelCurses=True)
        if case == "availability":
            config.update(
                enableTreasureRoomType=False, enableShopRoomType=True, enableLevelCurses=True,
                enableLevelCurseLabyrinth=True, enablePlanetariumRoomType=True)
        if case in ("showcase", "coop"):
            preferences["modConfigMenu"]["persistent"]["config"]["showSearchText"] = True
        write_json(slot / "save1.dat", preferences)
    dest = mod / "candidate.lua"
    stage_test = case in rooms or case in ("benchmark", "baseline", "mechanics", "languages", "latency", "classic", "entrances", "abp-fixtures")
    if case == "coop" and language == "during":
        # Only the device ID is synthetic. Isaac creates both player entities.
        source = bundle.read_text(encoding="utf8")
        key = "Isaac.GetPlayer(i).ControllerIndex"
        require(source.count(key) == 1, "Update the second player input hook")
        dest.write_text(source.replace(key, f"(i == 1 and 0 or {key})"), encoding="utf8")
    elif stage_test:
        dest.write_text(inject(bundle.read_text(encoding="utf8"), case, profile.edition),
                        encoding="utf8", newline="\n")
    else:
        shutil.copyfile(bundle, dest)
        require(digest(dest) == digest(bundle), "Bundle mismatch")
    (mod / "trials.lua").write_text(f"return {args.trials}\n", encoding="ascii")

    def play(phase, mode):
        return session(profile, mod, case, phase, mode)

    if case == "abp-search":
        first = play("extended", "fresh")
        require(first[-1] == "PASS", "Afterbirth+ cancellation did not finish")
        saved = json.loads(regular(mod / "save1.dat").read_text(encoding="utf8"))["trsLegacy"]
        result = saved["lastSearch"]
        require(result["outcome"] == "Stopped by player" and result["elapsed"] >= 1000
                and result["curse"] == "Darkness", "Unexpected search result: " + str(result))
        return {"result": result, "checks": [s for s in first if s.startswith("DLC ")]}
    if case == "edition":
        first = play("start", "fresh")
        second = play("relaunch", "resume")
        verify_resume([first, second])
        require(second[-1] == "PASS", "Edition check incomplete")
        if profile.edition == "abp":
            result = json.loads(regular(mod / "save1.dat").read_text(encoding="utf8"))["trsLegacy"]["lastSearch"]
            require(result["outcome"] == "Matched" and result["moved"] and result["room"] == "Shop",
                    "Missing saved Afterbirth+ swap result")
            second.append("DLC result " + str(result))
        return [s for s in first + second if s.startswith(("DLC ", "SNAP ", "EDITION "))]
    if case == "abp-fixtures":
        return [s for s in play("controlled", "fresh") if s.startswith("CHECK ")]
    if case == "entrances":
        if profile.edition == "abp":
            return [s for s in play("compare", "fresh") if s.startswith("DOOR ")]
        legacy = (HERE / "afterbirth.lua").read_text(encoding="utf8")
        (mod / "legacy_check.lua").write_text(legacy + "\n" + bundle.read_text(encoding="utf8"),
                                             encoding="utf8", newline="\n")
        checks = [s for s in play("compare", "stage") if s.startswith("DOOR ")]
        require("DOOR Afterbirth+ simulated checks=21" in checks, "Legacy branch not exercised")
        return checks
    if case in rooms:
        first = play("start", "fresh")
        require(first[-1] == "SAVED", "No run saved for relaunch")
        second = play("relaunch", "resume")
        verify_resume([first, second])
        require(second[-1] == "PASS", "Room visit incomplete")
        return [s for s in first + second if s.startswith(("CHECK ", "SNAP "))]
    if case in ("latency", "classic"):
        lines = play("sample", "stage")
        return [s for s in lines if s.startswith("SAMPLE ")]
    if case == "restart":
        lines = play("test", "fresh")
        return [s for s in lines if s.startswith("RESTART ")]
    if case in PROBES and case not in EFFECTS:
        lines = play("start", "fresh")
        require(lines[-1] == "PASS", "Incomplete start probe")
        if case in RESTARTS:
            verify_restart(lines, case == "restart-progress")
        return [s for s in lines if s.startswith("CHECK ")]
    if case == "availability" or case in EFFECTS:
        first = play("start", "fresh")
        require(first[-1] == "SAVED", "No saved run to continue")
        resumed = play("relaunch", "resume")
        checks = [s for s in first + resumed if s.startswith("STATE ")]
        require(len(checks) == 3 and len(set(checks)) == 1 and resumed[-1] == "PASS",
                "Starting curse, seed or floor changed on Continue")
        return [s for s in first + resumed if s.startswith(("CHECK ", "STATE "))]
    if case in ("coop", "showcase"):
        phase = language if case == "coop" else "start"
        lines = play(phase, "fresh")
        require(lines[-1] == "PASS", "Scenario did not finish")
        if case == "showcase":
            frames(profile.run / "screenshots", "en", args.size, SHOWCASE)
        return [s for s in lines if s.startswith(("COOP ", "SHOW ", "PNG "))]
    if case == "languages":
        lines = play(str(language), "stage")
        overflow = [line for line in lines if line.startswith("OVERFLOW ")]
        require(not overflow, f"Help text overflow in {language}: {overflow}")
        if args.screenshots:
            frames(profile.run / "screenshots", language, args.size)
        summary = next(line for line in lines if line.startswith("LANG "))
        print(" ", summary, flush=True)
        return summary.split()[1]
    if case in ("benchmark", "baseline"):
        return metrics(play("timing", "stage"), args.trials)
    if case == "mechanics":
        checks = []
        for test in ("priority", "doors"):
            checks += [s for s in play(test, "stage") if s.startswith(("Priority ", "Door case "))]
        return checks
    first = play("start", "fresh")
    fresh = play("relaunch", "resume")
    if case == "smoke":
        require(any(s.startswith("RESULT ") for s in first)
                and [s for s in first if s.startswith("RESULT ")] ==
                [s for s in fresh if s.startswith("RESULT ")], "Lost saved menu result")
    else:
        verify_resume([first, fresh])
        if case == "sacrifice":
            play("inside", "resume")
    return {}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--edition", choices=PROFILES, default="plus")
    parser.add_argument("--suite", choices=("all", *CASES, *PROBES, "coop", "showcase", "restart", "availability", "latency", "classic", "entrances", "relocation", "edition", "abp-search", "abp-fixtures"),
                        default="all")
    parser.add_argument("--room", choices=(*ROOMS, "curse", "sacrifice"), nargs="+",
                        help="Select relocation cases in the order to test")
    parser.add_argument("--controlled", action="store_true",
                        help="Set up a distant target from a natural nearby match on Afterbirth+")
    parser.add_argument("--xl-fixture", action="store_true",
                        help="Exchange an open Shop and a distant treasure before the XL Dice test")
    parser.add_argument("--diagnostics", action="store_true", help="Trace relocation guards on Repentance")
    parser.add_argument("--xl", action="store_true",
                        help="Test real two-treasure XL layouts during relocation")
    parser.add_argument("--language", choices=LANGUAGES, help="Limit the language checks")
    parser.add_argument("--screenshots", action="store_true", help="Capture the language tests")
    parser.add_argument("--size", default="640x360", help="Window size, e.g. 2560x1080")
    parser.add_argument("--slot", type=int, choices=(1, 2, 3), default=2)
    parser.add_argument("--trials", type=int, choices=range(1, 13), default=4)
    parser.add_argument("--baseline", type=Path, help="Trusted previous compiled main.lua")
    parser.add_argument("--snapshot", help="Use a verified build from a completed integration run")
    parser.add_argument("--trace-menu", action="store_true", help="Log private pause menu navigation")
    for name in ("game", "steam", "mcm", "save"):
        parser.add_argument("--" + name, type=Path)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true", help="Validate prerequisites only")
    mode.add_argument("--recover", action="store_true", help="Restore an interrupted profile")
    args = parser.parse_args()
    require(not args.xl_fixture or (args.xl and args.room == ["dice"]),
            "Use --xl-fixture only with --xl --room dice")
    require(not args.controlled or (args.edition == "abp" and args.suite == "relocation" and args.room
            and not set(args.room).intersection({"treasure", "shop", "secret"})),
            "Use --controlled only for specific rare Afterbirth+ relocation targets")
    require(args.suite not in ("abp-search", "abp-fixtures") or args.edition == "abp",
            "Use --edition abp for Afterbirth+ tests")
    if args.edition == "abp" and args.suite == "relocation":
        require(all(case in ABP_ROOMS for case in args.room or ()),
                "Afterbirth+ supports relocation only for " + ", ".join(ABP_ROOMS))
    require(not args.room or (args.suite == "relocation" and len(set(args.room)) == len(args.room)),
            "Specify each --room once with --suite relocation")
    require(not args.diagnostics or (args.suite == "relocation" and args.edition != "abp"),
            "Diagnostics require Repentance relocation")
    require(not args.xl or args.suite == "classic" or (args.suite == "relocation" and args.edition != "abp" and args.room
                           and set(args.room) <= set(room_cases(args.edition, True)) - {"treasure"}),
            "Select specific special rooms for XL relocation on Repentance or Repentance+")
    require(args.suite != "classic" or args.edition == "plus", "Classic placement needs Repentance+")
    require(args.suite not in (*PROBES, "availability") or args.edition != "abp",
            "The availability suite checks Repentance features")
    require(re.fullmatch("[0-9]{3,4}x[0-9]{3,4}", args.size), "Expected WIDTHxHEIGHT")
    args.size = tuple(map(int, args.size.split("x")))
    require(640 <= args.size[0] <= 4096 and 360 <= args.size[1] <= 2160, "Unsupported window size")
    require(not args.screenshots or args.suite == "languages",
            "Use --screenshots with --suite languages")
    require(sys.platform == "win32" and sys.version_info >= (3, 11),
            "Requires Windows and Python 3.11 or newer")
    import msvcrt
    games = folder(5) / "My Games"
    root = folder(28) / "TRS-Integration"
    root.mkdir(exist_ok=True)
    regular(root)
    with (root / "lock").open("a+b") as lock:
        lock.seek(0)
        msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        lease = root / "active.json"
        if args.recover:
            require(lease.is_file(), "No interrupted integration session")
            token = json.loads(regular(lease).read_text())
            require(isinstance(token, str) and re.fullmatch("[a-f0-9]{32}", token), "Invalid lease")
            before = json.loads(regular(regular(root / token) / "before.json").read_text())
            Profile(games, root, token, closed, before.get("edition", "plus")).restore()
            return
        token = uuid.uuid4().hex
        run = root / token
        run.mkdir()
        print(f"Reports and local backups: {run}", flush=True)
        profile = Profile(games, root, token, closed, args.edition)
        profile.check()
        game, menu, save = discover(args)
        require((game / "isaac-ng.exe").is_file() and (game / "resources/packed").is_dir(),
                "Missing game files")
        require((ROOT / "node_modules/typescript-to-lua/dist/tstl.js").is_file(),
                "Install project dependencies first")
        require((Path(os.environ["SystemRoot"]) /
                 "Microsoft.NET/Framework64/v4.0.30319/csc.exe").exists(), "Missing .NET compiler")
        print(f"Game: {game}\nMCM: {menu}\nSource slot: {save.name}", flush=True)
        if args.check:
            return
        bundle = run / "build.lua"
        if args.snapshot:
            require(re.fullmatch("[a-f0-9]{32}", args.snapshot), "Invalid snapshot ID")
            old = regular(root / args.snapshot)
            prior = json.loads(regular(old / "report.json").read_text())
            shutil.copyfile(regular(old / "build.lua"), bundle)
            require(prior["restored"] and not prior.get("failure") and digest(bundle) == prior["bundle"],
                    "Missing verified build")
        else:
            subprocess.run(["node", "node_modules/typescript-to-lua/dist/tstl.js"],
                           cwd=ROOT, check=True)
            shutil.copyfile(ROOT / "mod/main.lua", bundle)
        mod = stage(run, game, menu, save)
        if args.trace_menu:
            (run / "trace-menu").touch()
        if args.controlled:
            (run / "controlled").touch()
        if args.xl_fixture:
            (run / "xl-fixture").touch()
        if args.diagnostics:
            (run / "diagnostics").touch()
        if args.xl:
            (run / "xl").touch()
        require(installed_edition(game) == profile.edition
                and digest(game / "isaac-ng.exe") == digest(run / "game/isaac-ng.exe"),
                "Game changed while preparing the test")
        if args.screenshots or args.suite == "showcase":
            enable_screenshots(run, mod)
        if args.suite in ("coop", *RESTARTS, *EFFECTS):
            (run / "screenshots").mkdir()
        cases = list(CASES) if args.suite == "all" else [args.suite]
        if args.suite == "relocation":
            cases = args.room or (["shop", "treasure", "secret"] if args.edition == "abp" else [*ROOMS, "curse", "sacrifice"])
        if args.baseline:
            require("benchmark" in cases and args.baseline.is_file(),
                    "--baseline requires a local bundle and the benchmark suite")
            cases.insert(cases.index("benchmark"), "baseline")
        report = {"bundle": digest(bundle), "game": digest(game / "isaac-ng.exe"), "edition": args.edition,
                  "size": args.size, "cases": {}, "restored": False}
        try:
            profile.suspend(save.parent)
            for case in cases:
                if case == "coop":
                    details = {phase: run_case(profile, mod, case, bundle, args, phase)
                               for phase in ("after", "during")}
                elif case == "languages":
                    details = []
                    for code in ([args.language] if args.language else LANGUAGES):
                        actual = run_case(profile, mod, case, bundle, args, code)
                        require(actual == code, f"Expected {code}, Isaac loaded {actual}")
                        details.append(actual)
                    if args.screenshots:
                        output = write_gallery(run / "screenshots", details, args.size)
                        print(f"Screenshot gallery: {output}", flush=True)
                else:
                    details = run_case(profile, mod, case,
                                       args.baseline if case == "baseline" else bundle, args)
                report["cases"][case] = details
                print(f"PASS {case}", flush=True)
            if "baseline" in cases:
                times = report["cases"]
                change = times["benchmark"]["mean_ms"] / times["baseline"]["mean_ms"] - 1
                print(f"Mean elapsed time change: {change:+.1%}")
        except BaseException as exc:
            report["failure"] = str(exc) or "Interrupted"
            raise
        finally:
            try:
                if lease.exists() and json.loads(lease.read_text()) == token:
                    profile.restore()
                    report["restored"] = True
            finally:
                write_json(run / "report.json", report)
                if lease.exists():
                    print("Do not open Isaac. Resolve the error and run --recover.", file=sys.stderr)


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        sys.exit(f"Integration test failed: {error}")
