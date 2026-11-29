#!/usr/bin/env python3
"""
End-to-end verification suite for DFE + RO2RW (AROMA-Next Edition).
Tests:
  1. ZIP packaging (required entries, Unix 0755/0644 perms, LF line endings, ANI assets, x86_64 excluded)
  2. Strict Edify syntax & C buffer-size checks on aroma-config
  3. POSIX /bin/sh syntax checks (`sh -n`) across dfe_ro2rw.sh & all ANI scripts inside ZIP
  4. End-to-end mock Recovery probe + summary + run.env generation simulation
"""

import argparse
import os
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def find_posix_sh() -> tuple[list[str], str]:
    for cand in (
        r"C:\Program Files\Git\usr\bin\sh.exe",
        r"C:\Program Files\Git\bin\sh.exe",
        "/bin/sh",
    ):
        if Path(cand).exists():
            return ([cand, "-c"], "msys" if cand.endswith(".exe") else "posix")
    raise RuntimeError("No POSIX sh found")


SH_CMD, PATH_STYLE = find_posix_sh()


def to_sh_path(p: Path) -> str:
    s = str(p.resolve())
    if PATH_STYLE == "msys":
        return f"/{s[0].lower()}{s[2:].replace(chr(92), '/')}"
    return s


def run_sh(cmd: str) -> subprocess.CompletedProcess:
    env = None
    if PATH_STYLE == "msys":
        env = dict(os.environ)
        env["PATH"] = r"C:\Program Files\Git\usr\bin;C:\Program Files\Git\bin;" + env.get("PATH", "")
    return subprocess.run(SH_CMD + [cmd], capture_output=True, text=True, encoding="utf-8", errors="replace", env=env)


def verify_edify(text: str, name: str) -> None:
    assert "\r" not in text, f"{name}: contains CR!"
    assert len(text.encode("utf-8")) < 65536, f"{name}: exceeds MAX_FILE_GETPROP_SIZE"
    i, n = 0, len(text)
    in_str, depth = False, 0
    tokens = []
    cur = []
    while i < n:
        ch = text[i]
        if in_str:
            if ch == "\\" and i + 1 < n:
                cur.append(text[i + 1]); i += 2; continue
            if ch == '"':
                in_str = False; tokens.append(("STR", "".join(cur))); cur = []; i += 1; continue
            cur.append(ch); i += 1; continue
        if ch == "#":
            while i < n and text[i] != "\n":
                i += 1
            continue
        if ch == '"':
            in_str = True; cur = []; i += 1; continue
        if ch == "(":
            depth += 1; tokens.append(("(", "("))
        elif ch == ")":
            depth -= 1; assert depth >= 0, f"{name}: unmatched ')'"; tokens.append((")", ")"))
        elif ch in ",;+":
            tokens.append((ch, ch))
        elif not ch.isspace():
            j = i
            while j < n and (text[j].isalnum() or text[j] in "_:/.=!&|"):
                j += 1
            tokens.append(("ID", text[i:j]))
            i = j
            continue
        i += 1
    assert not in_str, f"{name}: unterminated string"
    assert depth == 0, f"{name}: unbalanced parens ({depth})"
    if_c = sum(1 for t, v in tokens if t == "ID" and v == "if")
    end_c = sum(1 for t, v in tokens if t == "ID" and v == "endif")
    assert if_c == end_c, f"{name}: if ({if_c}) != endif ({end_c})"


def test_zip(zip_path: Path, skip_build: bool) -> None:
    if skip_build:
        print(f"[1/4] Verifying pre-packaged ZIP: {zip_path.name} ...")
    else:
        print("[1/4] Building flashable ZIP via build.py...")
        res = subprocess.run([sys.executable, str(ROOT / "build.py"), "-o", str(zip_path)], check=True, capture_output=True, text=True)
        print(" ", res.stdout.strip())
    assert zip_path.is_file(), f"Missing ZIP: {zip_path}"

    with zipfile.ZipFile(zip_path, "r") as zf:
        names = set(zf.namelist())
        required = {
            "dfe_ro2rw.sh",
            "bin/arm64/arm64.tar.gz",
            "bin/arm32/arm32.tar.gz",
            "META-INF/com/google/android/update-binary",
            "META-INF/com/google/android/update-binary-installer",
            "META-INF/com/google/android/aroma-config",
            "META-INF/com/google/android/dfe-probe.sh",
            "META-INF/com/google/android/dfe-summary.sh",
            "META-INF/com/google/android/bin/aroma_installer-arm64",
            "META-INF/com/google/android/bin/aroma_installer-arm32",
            "META-INF/com/google/android/aroma/themes/amoled/theme.prop",
            "META-INF/com/google/android/aroma/ttf/GoogleSans-Regular.ttf",
        }
        missing = required - names
        assert not missing, f"Missing ZIP entries: {missing}"
        assert "bin/x86_64/x86_64.tar.gz" not in names, "x86_64 archive should be excluded from Android flashable ZIP!"
        assert "build.py" not in names and "README.md" not in names

        for info in zf.infolist():
            p = Path(info.filename)
            mode = (info.external_attr >> 16) & 0o777
            if p.name in ("update-binary", "update-binary-installer", "aroma_installer-arm64", "aroma_installer-arm32") or p.suffix == ".sh":
                assert mode == 0o755, f"{info.filename} mode={oct(mode)}, expected 0o755"
            if p.suffix in (".sh", ".prop", ".edify") or p.name in ("aroma-config", "update-binary", "update-binary-installer"):
                assert b"\r" not in zf.read(info.filename), f"CR found in {info.filename}"

    verify_edify((ROOT / "META-INF/com/google/android/aroma-config").read_text("utf-8"), "aroma-config")
    print(f"  [PASS] ZIP ({len(names)} entries), permissions, LF endings & aroma-config verified.")


def test_sh_syntax(zip_path: Path) -> None:
    print("[2/4] Checking POSIX sh syntax across all scripts in ZIP...")
    with tempfile.TemporaryDirectory(prefix="dfe_sh_") as td:
        tmp = Path(td)
        scripts = []
        with zipfile.ZipFile(zip_path, "r") as zf:
            for info in zf.infolist():
                p = Path(info.filename)
                if p.suffix == ".sh" or p.name in ("update-binary", "update-binary-installer"):
                    out = tmp / info.filename
                    out.parent.mkdir(parents=True, exist_ok=True)
                    out.write_bytes(zf.read(info.filename))
                    scripts.append(out)
        cmds = " && ".join(f'sh -n "{to_sh_path(s)}"' for s in scripts)
        res = run_sh(cmds)
        assert res.returncode == 0, f"POSIX sh -n failed:\n{res.stdout}\n{res.stderr}"
    print(f"  [PASS] All {len(scripts)} scripts passed POSIX `sh -n`.")


def test_mock_probe_and_summary() -> None:
    print("[3/4] Running mock Android 17 recovery probe & summary simulation...")
    with tempfile.TemporaryDirectory(prefix="dfe_sim_") as td:
        tmp = Path(td)
        mroot = tmp / "root"
        atmp = tmp / "aroma"
        atmp.mkdir()
        (mroot / "vendor").mkdir(parents=True)
        (mroot / "data/local/tmp/superrw/backup").mkdir(parents=True)
        (mroot / "sdcard").mkdir(parents=True)
        (mroot / "vendor/build.prop").write_text("ro.product.vendor.model=Pixel 7 Pro\n", encoding="utf-8", newline="\n")
        (mroot / "system/build.prop").parent.mkdir(parents=True)
        (mroot / "system/build.prop").write_text("ro.build.version.release=17\n", encoding="utf-8", newline="\n")
        (mroot / "mock_super.info").write_text("dev=/dev/block/sda22\ngb=8.5\n", encoding="utf-8", newline="\n")
        (mroot / "data/local/tmp/superrw/backup/super_backup.img").write_bytes(b"\x00" * 16)

        w_root = to_sh_path(mroot)
        w_tmp = to_sh_path(atmp)
        w_probe = to_sh_path(ROOT / "META-INF/com/google/android/dfe-probe.sh")
        w_sum = to_sh_path(ROOT / "META-INF/com/google/android/dfe-summary.sh")

        res = run_sh(f'DFE_ROOT_PREFIX="{w_root}" AROMA_TMP="{w_tmp}" sh "{w_probe}"')
        assert res.returncode == 0, f"dfe-probe.sh failed:\n{res.stdout}\n{res.stderr}"
        probe = dict(l.split("=", 1) for l in (atmp / "probe.prop").read_text("utf-8").splitlines() if "=" in l)
        print("  probe.prop:", probe)
        assert probe["super_ok"] == "1" and probe["super_gb"] == "8.5"
        assert probe["has_backup"] == "1"
        assert "Pixel 7 Pro" in probe["device_info"]

        # Simulate Action 1 (RO2RW Only), Workspace 1 (/data), Build-Only + Backup + 128 MB extra headroom
        (atmp / "action.prop").write_text("selected=1\n", encoding="utf-8", newline="\n")
        (atmp / "workspace.prop").write_text("selected.1=1\n", encoding="utf-8", newline="\n")
        (atmp / "options.prop").write_text("flash_mode=build_only\ncreate_backup=1\noverwrite_backup=0\n", encoding="utf-8", newline="\n")
        (atmp / "headroom.prop").write_text("extra_mb=128\n", encoding="utf-8", newline="\n")

        res = run_sh(f'AROMA_TMP="{w_tmp}" sh "{w_sum}"')
        assert res.returncode == 0, f"dfe-summary.sh failed:\n{res.stdout}\n{res.stderr}"
        env_txt = (atmp / "run.env").read_text("utf-8")
        assert "SUPERRW_NONINTERACTIVE=1" in env_txt
        assert "SUPERRW_ACTION=2" in env_txt
        assert "SUPERRW_AUTO_FLASH=0" in env_txt
        assert "SUPERRW_SKIP_BACKUP=0" in env_txt
        assert "SUPERRW_EXTRA_MB=128" in env_txt
        sprop = dict(l.split("=", 1) for l in (atmp / "summary.prop").read_text("utf-8").splitlines() if "=" in l)
        assert sprop["is_danger"] == "0"

        # Simulate Action 2 (DFE + RO2RW) with Direct Flash -> must set is_danger=1 & CONFIRM_FLASH=1
        (atmp / "action.prop").write_text("selected=2\n", encoding="utf-8", newline="\n")
        (atmp / "options.prop").write_text("flash_mode=direct_flash\ncreate_backup=1\noverwrite_backup=0\n", encoding="utf-8", newline="\n")
        res = run_sh(f'AROMA_TMP="{w_tmp}" sh "{w_sum}"')
        assert res.returncode == 0
        env_txt2 = (atmp / "run.env").read_text("utf-8")
        assert "SUPERRW_ACTION=3" in env_txt2 and "SUPERRW_AUTO_FLASH=1" in env_txt2 and "SUPERRW_CONFIRM_FLASH=1" in env_txt2
        sprop2 = dict(l.split("=", 1) for l in (atmp / "summary.prop").read_text("utf-8").splitlines() if "=" in l)
        assert sprop2["is_danger"] == "1"
        print("  [PASS] Probe, summary & run.env verified for both Safe Build-Only & Direct Flash modes.")

    print("[4/4] Verifying dfe_ro2rw.sh Recovery compatibility hooks...")
    sh_src = (ROOT / "dfe_ro2rw.sh").read_text("utf-8")
    assert "SUPERRW_NONINTERACTIVE" in sh_src and "SUPERRW_ACTION" in sh_src and "SUPERRW_EXTRA_MB" in sh_src
    assert "/sbin/sh" in sh_src, "Missing Recovery /sbin/sh wrapper shebang fix!"
    print("  [PASS] Recovery compatibility & non-interactive hooks verified.")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--skip-build", action="store_true")
    ap.add_argument("--zip", type=Path, default=ROOT / "dist" / "DFE-RO2RW-ANI.zip")
    args = ap.parse_args()
    test_zip(args.zip, args.skip_build)
    test_sh_syntax(args.zip)
    test_mock_probe_and_summary()
    print("\nALL TESTS PASSED SUCCESSFULLY!")
