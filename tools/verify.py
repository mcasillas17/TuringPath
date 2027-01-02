"""Run Godot checks with disposable saves. Treat engine errors as test failures."""
import argparse
import os
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
HEADLESS = """
check landmarks designs field tower wardrobe progress progression workbench input daily
journey_rules guide_sweep player layout pacing foley_events cue_sweep foley achievements
sync_merge architecture profile_migration connected_play stories journey campaign_input
""".split()
GRAPHICS = "scenery hop board_journey journal walk_ui menus motion trail".split()
ERROR = re.compile(r"(?:SCRIPT )?ERROR:|^FAIL |ObjectDB instances were leaked", re.M)


def verify(godot, home, graphics):
    # Keep the user's game, editor preferences and cloud overrides out of test runs.
    env = {k: v for k, v in os.environ.items() if not k.startswith(("TURING_", "GODOT_ANDROID_"))}
    env.update(HOME=home, XDG_CONFIG_HOME=home + "/config", XDG_DATA_HOME=home + "/data",
               XDG_CACHE_HOME=home + "/cache")

    def run(name, *args):
        print(f"Running {name}", flush=True)
        proc = subprocess.run([godot, *args], cwd=ROOT, env=env, text=True,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=600)
        if proc.returncode or ERROR.search(proc.stdout):
            print(proc.stdout, flush=True)
            raise SystemExit(f"Failed {name} (Godot exit {proc.returncode})")
        if proc.stdout.strip() and name != "import":
            print(proc.stdout.strip().splitlines()[-1], flush=True)

    run("import", "--headless", "--import")
    run("boot", "--headless", "--quit-after", "100", "res://game/main.tscn")
    for suite in HEADLESS:
        timing = ["--fixed-fps", "60"] if suite == "campaign_input" else []
        run(suite, "--headless", *timing, "--script", f"res://tests/{suite}.gd")
    if graphics:
        for suite in GRAPHICS:
            run(suite, "--audio-driver", "Dummy", "--fixed-fps", "60", "--disable-vsync",
                "--script", f"res://tests/{suite}.gd")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--graphics", action="store_true", help="Also run the eight display suites")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="turing-verify-") as tmp:
        verify(os.environ.get("GODOT_BIN", "godot"), tmp, args.graphics)
