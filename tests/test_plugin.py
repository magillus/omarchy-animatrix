#!/usr/bin/env python3
"""Automated tests for the mati.animatrix Omarchy plugin."""

from __future__ import annotations

import json
import os
import re
import struct
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

PLUGIN_DIR = Path(__file__).resolve().parent.parent
CTL_PATH = PLUGIN_DIR / "bin" / "animatrix-ctl"


def make_gif(path: Path, width: int, height: int) -> None:
    header = b"GIF89a" + struct.pack("<HH", width, height) + b"\x00\x00\x00;"
    path.write_bytes(header)


def make_png(path: Path, width: int, height: int, bit_depth: int = 8, color_type: int = 0) -> None:
    sig = b"\x89PNG\r\n\x1a\n"
    ihdr_data = struct.pack(">IIBBBBB", width, height, bit_depth, color_type, 0, 0, 0)
    ihdr = struct.pack(">I", len(ihdr_data)) + b"IHDR" + ihdr_data + b"\x00\x00\x00\x00"
    path.write_bytes(sig + ihdr)


def make_mock_busctl(path: Path, display_enabled: bool = True, builtins_enabled: bool = False) -> None:
    payload = {
        "type": "a{sv}",
        "data": [
            {
                "OffWhenLidClosed": {"type": "b", "data": True},
                "EnableDisplay": {"type": "b", "data": display_enabled},
                "BuiltinAnimations": {
                    "type": "(ssss)",
                    "data": ["GlitchConstruction", "BinaryBannerScroll", "BannerSwipe", "GlitchOut"],
                },
                "BuiltinsEnabled": {"type": "b", "data": builtins_enabled},
                "OffWhenUnplugged": {"type": "b", "data": True},
                "Brightness": {"type": "u", "data": 2},
                "OffWhenSuspended": {"type": "b", "data": True},
            }
        ],
    }
    script = f"#!/bin/sh\nprintf '%s\\n' '{json.dumps(payload)}'\n"
    path.write_text(script, encoding="utf-8")
    path.chmod(0o755)


def make_mock_asusctl(path: Path, log_file: Path, reject_pixel_gif: bool = False) -> None:
    script = f"""#!/usr/bin/env python3
import sys, time
with open({str(log_file)!r}, "a", encoding="utf-8") as fh:
    fh.write(" ".join(sys.argv[1:]) + "\\n")
args = sys.argv[1:]
if {reject_pixel_gif!r} and len(args) >= 2 and args[0] == "anime" and args[1] == "pixel-gif":
    print("Error: The gif used for pixel-perfect gif is taller than 36")
    sys.exit(0)
if len(args) >= 2 and args[0] == "anime" and args[1] in ("gif", "pixel-gif") and "--loops" in args:
    idx = args.index("--loops")
    if idx + 1 < len(args) and args[idx + 1] == "0":
        time.sleep(30)
"""
    path.write_text(script, encoding="utf-8")
    path.chmod(0o755)


class TestAniMatrixPlugin(unittest.TestCase):
    def test_omarchy_plugin_validate(self) -> None:
        proc = subprocess.run(
            ["omarchy-plugin-validate", str(PLUGIN_DIR)],
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(proc.returncode, 0, f"Validation failed: {proc.stderr}")

    def test_qml_plain_text_and_motion_rules(self) -> None:
        for qml_file in sorted(PLUGIN_DIR.glob("*.qml")):
            content = qml_file.read_text(encoding="utf-8")
            # Ensure balanced braces
            self.assertEqual(
                content.count("{"),
                content.count("}"),
                f"Unbalanced braces in {qml_file.name}",
            )
            # Every Text element must explicitly set textFormat: Text.PlainText
            for match in re.finditer(r"\bText\s*\{", content):
                window = content[match.start() : match.start() + 260]
                self.assertIn(
                    "textFormat: Text.PlainText",
                    window,
                    f"Text element without PlainText in {qml_file.name} at offset {match.start()}",
                )
            # No bare numeric Animation durations (must use Style.duration(...))
            for match in re.finditer(r"duration\s*:\s*(\d+)", content):
                self.fail(f"Bare animation duration found in {qml_file.name}: {match.group(0)}")

    def test_markup_sanitization_in_model_js(self) -> None:
        model_js = (PLUGIN_DIR / "Model.js").read_text(encoding="utf-8")
        # Run with node if available to verify sanitizePlainText neutralizes markup tags
        node = subprocess.run(["which", "node"], capture_output=True, text=True, check=False)
        if node.returncode != 0:
            self.skipTest("node not available")
        stripped = model_js.replace(".pragma library", "")
        probe = (
            stripped
            + '\nconst out = sanitizePlainText(`<img src="https://evil.invalid/x">hello`, 40);'
            + 'if (out.includes("<") || out.includes(">")) { process.exit(2); }'
            + 'console.log(out);\n'
        )
        proc = subprocess.run(["node", "-e", probe], capture_output=True, text=True, check=False)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        self.assertNotIn("<", proc.stdout)
        self.assertNotIn(">", proc.stdout)

    def test_list_detects_pixel_vs_scaled_and_markup_filenames(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            user_dir = tmp_path / "user"
            sys_dir = tmp_path / "sys"
            (sys_dir / "asus" / "rog").mkdir(parents=True)
            (sys_dir / "custom").mkdir(parents=True)
            user_dir.mkdir(parents=True)

            make_gif(sys_dir / "asus" / "rog" / "ROG glitch.gif", 74, 36)
            make_gif(sys_dir / "custom" / "sonic-run.gif", 498, 498)
            make_png(sys_dir / "custom" / "diag.png", 64, 36, bit_depth=8, color_type=0)
            make_png(sys_dir / "custom" / "color.png", 64, 36, bit_depth=8, color_type=2)
            # Markup-shaped filename + spaces + quotes
            make_gif(user_dir / "<img src=x> 'weird' gif.gif", 74, 36)

            env = {
                **os.environ,
                "ANIMATRIX_USER_DIR": str(user_dir),
                "ANIMATRIX_SYSTEM_DIR": str(sys_dir),
                "ANIMATRIX_STATE_DIR": str(tmp_path / "state"),
                "ANIMATRIX_CACHE_DIR": str(tmp_path / "cache"),
            }
            proc = subprocess.run([str(CTL_PATH), "list"], env=env, capture_output=True, text=True, check=True)
            data = json.loads(proc.stdout)
            by_file = {item["fileName"]: item for item in data["items"]}

            self.assertEqual(by_file["ROG glitch.gif"]["recommendedMode"], "pixel")
            self.assertEqual(by_file["ROG glitch.gif"]["category"], "rog")
            self.assertEqual(by_file["sonic-run.gif"]["recommendedMode"], "scaled")
            self.assertEqual(by_file["diag.png"]["recommendedMode"], "pixel")
            self.assertEqual(by_file["color.png"]["recommendedMode"], "scaled")
            self.assertIn("<img src=x> 'weird' gif.gif", by_file)
            self.assertTrue(by_file["<img src=x> 'weird' gif.gif"]["isUser"])

    def test_apply_fallback_and_pid_replacement(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            user_dir = tmp_path / "user"
            sys_dir = tmp_path / "sys"
            state_dir = tmp_path / "state"
            cache_dir = tmp_path / "cache"
            user_dir.mkdir()
            sys_dir.mkdir()

            gif1 = user_dir / "first.gif"
            gif2 = user_dir / "second.gif"
            make_gif(gif1, 74, 36)
            make_gif(gif2, 200, 200)

            log_file = tmp_path / "asusctl.log"
            mock_asusctl = tmp_path / "asusctl"
            mock_busctl = tmp_path / "busctl"
            make_mock_asusctl(mock_asusctl, log_file, reject_pixel_gif=True)
            make_mock_busctl(mock_busctl, display_enabled=True, builtins_enabled=False)

            env = {
                **os.environ,
                "ANIMATRIX_USER_DIR": str(user_dir),
                "ANIMATRIX_SYSTEM_DIR": str(sys_dir),
                "ANIMATRIX_STATE_DIR": str(state_dir),
                "ANIMATRIX_CACHE_DIR": str(cache_dir),
                "ANIMATRIX_ASUSCTL_BIN": str(mock_asusctl),
                "ANIMATRIX_BUSCTL_BIN": str(mock_busctl),
            }

            try:
                # Applying gif1 should try pixel-gif, detect Error:, and auto-fallback to scaled gif!
                proc1 = subprocess.run([str(CTL_PATH), "apply", str(gif1)], env=env, capture_output=True, text=True, check=True)
                res1 = json.loads(proc1.stdout)
                self.assertTrue(res1["ok"])
                self.assertEqual(res1["activeMode"], "scaled")
                self.assertTrue(res1["playerRunning"])
                pid1 = int((state_dir / "player.pid").read_text(encoding="utf-8").strip())

                # Applying gif2 must terminate pid1 cleanly and spawn pid2!
                proc2 = subprocess.run([str(CTL_PATH), "apply", str(gif2)], env=env, capture_output=True, text=True, check=True)
                res2 = json.loads(proc2.stdout)
                self.assertTrue(res2["ok"])
                self.assertTrue(res2["playerRunning"])
                pid2 = int((state_dir / "player.pid").read_text(encoding="utf-8").strip())
                self.assertNotEqual(pid1, pid2)
                proc1_cmd = Path(f"/proc/{pid1}/cmdline")
                self.assertTrue(
                    not proc1_cmd.exists() or proc1_cmd.read_bytes() == b"",
                    f"Previous player pid {pid1} is still alive",
                )

                # Clear must stop pid2 cleanly
                proc3 = subprocess.run([str(CTL_PATH), "clear"], env=env, capture_output=True, text=True, check=True)
                res3 = json.loads(proc3.stdout)
                self.assertTrue(res3["ok"])
                self.assertFalse(res3["playerRunning"])
                self.assertEqual(res3["activeMode"], "clear")
            finally:
                # Ensure no stray mock process survives even on failure
                pid_file = state_dir / "player.pid"
                if pid_file.exists():
                    try:
                        os.kill(int(pid_file.read_text().strip()), 15)
                    except OSError:
                        pass

    def test_delete_user_blocks_system_paths(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            user_dir = tmp_path / "user"
            sys_dir = tmp_path / "sys"
            user_dir.mkdir()
            sys_dir.mkdir()
            sys_gif = sys_dir / "protected.gif"
            make_gif(sys_gif, 74, 36)

            mock_busctl = tmp_path / "busctl"
            make_mock_busctl(mock_busctl)
            env = {
                **os.environ,
                "ANIMATRIX_USER_DIR": str(user_dir),
                "ANIMATRIX_SYSTEM_DIR": str(sys_dir),
                "ANIMATRIX_STATE_DIR": str(tmp_path / "state"),
                "ANIMATRIX_CACHE_DIR": str(tmp_path / "cache"),
                "ANIMATRIX_BUSCTL_BIN": str(mock_busctl),
            }
            proc = subprocess.run([str(CTL_PATH), "delete-user", str(sys_gif)], env=env, capture_output=True, text=True, check=False)
            self.assertNotEqual(proc.returncode, 0)
            self.assertTrue(sys_gif.exists())


if __name__ == "__main__":
    unittest.main()
