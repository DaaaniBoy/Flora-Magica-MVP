"""Builds the Windows release: dist/FloraMagica-Setup-<version>.exe (installer) and
dist/FloraMagica-<version>-windows-portable.zip.

The installer is made with IExpress, which ships with Windows, so nothing else needs to be
installed. It installs per user (no admin), adds Start menu / desktop shortcuts and an
"Apps & features" uninstall entry (see installer/install.ps1 and installer/uninstall.ps1).

    python tools/build_installer.py [path-to-godot.exe]

Without a Godot path it uses the GODOT environment variable, or "godot" on PATH.
"""
import os
import re
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
STAGE = ROOT / "installer" / "build" / "stage"
DIST = ROOT / "dist"


def version() -> str:
    m = re.search(r'config/version="([^"]+)"', (ROOT / "project.godot").read_text(encoding="utf-8"))
    return m.group(1) if m else "1.0.0"


def export_game(godot: str) -> None:
    exe = STAGE / "FloraMagica.exe"
    print("exporting the game with", godot)
    subprocess.run([godot, "--headless", "--path", str(ROOT), "--export-release", "Windows Desktop", str(exe)],
                   check=True, timeout=900, stdout=subprocess.DEVNULL, stderr=subprocess.STDOUT)
    if not exe.exists() or not (STAGE / "FloraMagica.pck").exists():
        sys.exit("export failed: FloraMagica.exe / .pck not found")


def write_sed(target: Path, files: list) -> Path:
    lines = [
        "[Version]", "Class=IEXPRESS", "SEDVersion=3",
        "[Options]", "PackagePurpose=InstallApp", "ShowInstallProgramWindow=1", "HideExtractAnimation=0",
        "UseLongFileName=1", "InsideCompressed=0", "CAB_FixedSize=0", "CAB_ResvCodeSigning=0", "RebootMode=N",
        "InstallPrompt=%InstallPrompt%", "DisplayLicense=%DisplayLicense%", "FinishMessage=%FinishMessage%",
        "TargetName=%TargetName%", "FriendlyName=%FriendlyName%", "AppLaunched=%AppLaunched%",
        "PostInstallCmd=%PostInstallCmd%", "AdminQuietInstCmd=%AdminQuietInstCmd%",
        "UserQuietInstCmd=%UserQuietInstCmd%", "SourceFiles=SourceFiles",
        "[Strings]", "InstallPrompt=", "DisplayLicense=", "FinishMessage=",
        f"TargetName={target}", "FriendlyName=Flora Magica Setup",
        "AppLaunched=powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File install.ps1",
        "PostInstallCmd=<None>",
        "AdminQuietInstCmd=powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File install.ps1 -Silent",
        "UserQuietInstCmd=powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File install.ps1 -Silent",
    ]
    for i, f in enumerate(files):
        lines.append(f'FILE{i}="{f}"')
    lines += ["[SourceFiles]", f"SourceFiles0={STAGE}\\", "[SourceFiles0]"]
    for i in range(len(files)):
        lines.append(f"%FILE{i}%=")
    sed = ROOT / "installer" / "build" / "setup.sed"
    sed.write_text("\r\n".join(lines) + "\r\n", encoding="mbcs" if os.name == "nt" else "utf-8")
    return sed


def main() -> None:
    godot = sys.argv[1] if len(sys.argv) > 1 else os.environ.get("GODOT", "godot")
    v = version()
    shutil.rmtree(ROOT / "installer" / "build", ignore_errors=True)
    STAGE.mkdir(parents=True)
    DIST.mkdir(exist_ok=True)
    export_game(godot)
    shutil.copy(ROOT / "assets" / "icon.ico", STAGE)
    shutil.copy(ROOT / "assets" / "icon.png", STAGE)
    shutil.copy(ROOT / "installer" / "uninstall.ps1", STAGE)
    script = (ROOT / "installer" / "install.ps1").read_text(encoding="utf-8-sig").replace("__VERSION__", v)
    (STAGE / "install.ps1").write_text(script, encoding="utf-8-sig", newline="\r\n")

    # portable zip (just the game)
    zip_path = DIST / f"FloraMagica-{v}-windows-portable.zip"
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as z:
        for f in ("FloraMagica.exe", "FloraMagica.pck"):
            z.write(STAGE / f, f"Flora Magica/{f}")
    print("wrote", zip_path)

    target = DIST / f"FloraMagica-Setup-{v}.exe"
    if target.exists():
        target.unlink()
    files = ["FloraMagica.exe", "FloraMagica.pck", "icon.ico", "icon.png", "install.ps1", "uninstall.ps1"]
    sed = write_sed(target, files)
    print("packing the installer with IExpress (takes a minute)...")
    subprocess.run(["iexpress.exe", "/N", "/Q", str(sed)], check=True, timeout=900)
    if not target.exists():
        sys.exit("IExpress did not produce the installer")
    print("wrote", target, f"({target.stat().st_size / 1e6:.1f} MB)")


if __name__ == "__main__":
    main()
