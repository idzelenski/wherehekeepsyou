#!/usr/bin/env python3
from pathlib import Path, PurePosixPath
from zipfile import ZipFile
import hashlib, os, shutil, subprocess, sys

EXPECTED_SHA = "82c6c9b25cf08cfc113b24cebc8d6e8290a45eca40972853f3e769c2c21718cc"
DROPBOX_FOLDER_URL = "https://www.dropbox.com/scl/fo/9bv5b4rbqrr92mzs98mwv/AHga4OwI_jxK1dh2zYpSFiA?rlkey=vb0ourpj08tkvpk8cad0k2i4i&dl=1"
REPO = Path.cwd()

def run(command):
    subprocess.run(command, check=True)

def prepare():
    work = Path("/tmp/whky-0135")
    folder_zip, folder_dir, project_dir = work / "folder.zip", work / "folder", work / "project"
    shutil.rmtree(work, ignore_errors=True)
    folder_dir.mkdir(parents=True)
    project_dir.mkdir(parents=True)
    run(["curl", "-L", "--fail", "--retry", "4", "--retry-all-errors", "--max-time", "1200",
         DROPBOX_FOLDER_URL, "-o", str(folder_zip)])
    with ZipFile(folder_zip) as z:
        bad = z.testzip()
        if bad:
            raise SystemExit(f"Corrupt Dropbox folder archive member: {bad}")
        z.extractall(folder_dir)
    candidates = list(folder_dir.rglob("Where-He-Keeps-You-Godot-0.1.35*.zip"))
    if not candidates:
        raise SystemExit("The 0.1.35 project ZIP was not found in the shared Dropbox folder.")
    archive = candidates[0]
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    print(f"Archive: {archive}")
    print(f"SHA-256: {digest}")
    if digest != EXPECTED_SHA:
        raise SystemExit(f"Archive SHA mismatch. Expected {EXPECTED_SHA}, got {digest}")
    with ZipFile(archive) as z:
        bad = z.testzip()
        if bad:
            raise SystemExit(f"Corrupt project archive member: {bad}")
        projects = [PurePosixPath(n) for n in z.namelist() if PurePosixPath(n).name == "project.godot"]
        if len(projects) != 1:
            raise SystemExit(f"Expected exactly one project.godot, found {len(projects)}")
        prefix = projects[0].parent
        for item in z.infolist():
            member = PurePosixPath(item.filename)
            if member.is_absolute() or ".." in member.parts:
                raise SystemExit(f"Unsafe project ZIP member: {item.filename}")
            if member.parts[:len(prefix.parts)] != prefix.parts:
                continue
            relative = member.relative_to(prefix)
            if not relative.parts:
                continue
            target = project_dir.joinpath(*relative.parts)
            if item.is_dir():
                target.mkdir(parents=True, exist_ok=True)
            else:
                target.parent.mkdir(parents=True, exist_ok=True)
                with z.open(item) as src, target.open("wb") as dst:
                    shutil.copyfileobj(src, dst)
    required = [
        "project.godot", "scripts/game.gd", "scripts/interactable.gd",
        "tools/validate_scripts.gd", "assets/models/user_prison_door.glb",
        "assets/models/antagonist_machete.glb", "assets/models/user_antagonist.glb"
    ]
    for name in required:
        p = project_dir / name
        if not p.is_file() or p.stat().st_size == 0:
            raise SystemExit(f"Required project file missing or empty: {name}")
    game = (project_dir / "scripts/game.gd").read_text(encoding="utf-8")
    interactable = (project_dir / "scripts/interactable.gd").read_text(encoding="utf-8")
    markers = [
        'imported_door.scale = Vector3(2.55, 2.40, 2.55)',
        'keyhole_area.position = Vector3(door_width * 0.83, 1.12, 0.15)',
        'attachment.bone_idx = skeleton.find_bone("RightHand")',
        'var machete_scale := 0.32',
        'var palm_position := Vector3(0.0, 0.11, 0.02)',
        'var open_angles: Array[float] = [deg_to_rad(-90.0)]',
        'mat_wall.normal_texture = null',
    ]
    for marker in markers:
        if marker not in game:
            raise SystemExit(f"0.1.35 source marker missing: {marker}")
    if "Дверца шкафа закрыта." not in interactable:
        raise SystemExit("Outside wardrobe-close behavior is missing.")
    run(["rsync", "-a", "--delete", "--exclude=.git/", "--exclude=.github/",
         "--exclude=PATCHES/", "--exclude=RELEASES/", "--exclude=summary.txt",
         "--exclude=.gitignore", str(project_dir) + "/", str(REPO) + "/"])
    print("Exact 0.1.35 archive verified; complete source tree copied into checkout.")

def finalize():
    results = {k: os.environ.get(k, "skipped") for k in
               ["INSTALL_RESULT", "IMPORT_RESULT", "VALIDATE_RESULT", "MENU_RESULT", "GAME_RESULT"]}
    (REPO / ".gitignore").write_text(".godot/\n*.tmp\n*.bak\n", encoding="utf-8")
    (REPO / "summary.txt").write_text(
        "WHERE HE KEEPS YOU — CURRENT PROJECT SUMMARY\n"
        "Current release: 0.1.35\nEngine: Godot 4.7.2, GDScript, GL Compatibility renderer.\n"
        "GitHub: https://github.com/idzelenski/wherehekeepsyou\nBranch: main\n"
        "Synchronization: COMPLETE PROJECT SOURCE AND ASSETS FROM THE VERIFIED 0.1.35 ARCHIVE ARE COMMITTED TO MAIN.\n"
        "Authoritative archive: Where-He-Keeps-You-Godot-0.1.35 (1).zip\n"
        f"Archive SHA-256: {EXPECTED_SHA}\n\n"
        "Release 0.1.35 changes:\n"
        "- Prison door restored to accepted 0.1.30 positive-X transform, original imported materials, right-side keyhole, and matching wall/jamb geometry.\n"
        "- High-frequency plaster normal maps disabled on broad walls and ceiling; triplanar frequency reduced to remove ripple/shimmer.\n"
        "- Wardrobe leaf opens to 90 degrees and can be closed from outside.\n"
        "- Machete re-seated at palm height, explicitly bound to Skeleton3D RightHand bone index, blade raised and shortened.\n"
        "- Regression checks added for machete grip and outside wardrobe closing.\n\n"
        "Project scope: one prison cell. Main systems: first-person movement, flashlight, physical doors/drawers, lockpick, wardrobe hiding, stalker AI and capture sequence. Preserve working mechanics and change only requested areas.\n"
        "Controls: WASD move, mouse look, Shift sprint, Ctrl crouch, X flashlight, E interact, Q drop item, Esc pause; hold right mouse on keyhole with lockpick to pick the lock.\n\n"
        "GitHub synchronization workflow test results:\n"
        + "\n".join(f"{k}: {v}" for k, v in results.items()) + "\n"
        "Failed or skipped tests are recorded honestly; they do not change the verified archive identity.\n"
        "Safety: no credentials, passwords, private user data, or secrets belong in this file.\n",
        encoding="utf-8"
    )
    (REPO / "RELEASES").mkdir(exist_ok=True)
    (REPO / "RELEASES/0.1.35.md").write_text(
        "# Where He Keeps You — release 0.1.35\n\n"
        f"Archive SHA-256: {EXPECTED_SHA}\n\n"
        "The complete project source tree and assets from this exact archive are synchronized to GitHub main.\n\n"
        "Changes:\n"
        "- Restored the earlier 0.1.30 prison-door transform: positive X scale, original imported material orientation, right-side keyhole and matching north-wall edges.\n"
        "- Disabled the high-frequency plaster normal map on broad walls and ceiling; reduced triplanar projection frequency to remove visible ripple/shimmer.\n"
        "- Wardrobe leaf opens to 90 degrees and can be closed from outside.\n"
        "- Re-seated the machete at palm height, explicitly bound the RightHand bone index, raised and shortened the blade.\n"
        "- Extended regression checks for the machete grip and outside wardrobe closing.\n\n"
        "GitHub: https://github.com/idzelenski/wherehekeepsyou/tree/main\n"
        "Branch main is the authoritative full source snapshot for 0.1.35, not merely a patch or archive pointer.\n",
        encoding="utf-8"
    )
    (REPO / "RELEASES/0.1.35-rebuilt.md").write_text(
        "# Where He Keeps You — release 0.1.35\n\n"
        "The earlier rebuilt-snapshot note is superseded by the exact original 0.1.35 archive verified during the GitHub synchronization.\n\n"
        f"Authoritative archive SHA-256: {EXPECTED_SHA}\n\n"
        "The complete source tree and assets are committed to GitHub main: https://github.com/idzelenski/wherehekeepsyou/tree/main\n",
        encoding="utf-8"
    )
    changelog = REPO / "CHANGELOG.md"
    current = changelog.read_text(encoding="utf-8")
    if "## 0.1.35" not in current:
        entry = (
            "## 0.1.35 — Door transform, plaster stability, wardrobe and machete\n"
            "- Restored the accepted 0.1.30 positive-X prison-door transform, original materials and right-side keyhole.\n"
            "- Disabled high-frequency plaster normal maps on broad walls and ceiling; reduced triplanar projection frequency.\n"
            "- Wardrobe leaf opens to 90 degrees and closes from outside.\n"
            "- Re-seated the machete at palm height, bound it to the RightHand bone index, and raised/shortened the blade.\n"
            "- Extended regression checks for the machete grip and outside wardrobe closing.\n\n"
        )
        changelog.write_text(entry + current, encoding="utf-8")
    summary = REPO / "PROJECT_SUMMARY.md"
    text = summary.read_text(encoding="utf-8")
    marker = "## GitHub source synchronization — COMPLETE"
    if marker not in text:
        title = "# PROJECT SUMMARY — Where He Keeps You"
        status = (
            "\\n\\n## Current release — v0.1.35 (2026-12-08)\\n"
            f"Archive SHA-256: {EXPECTED_SHA}.\\n"
            "The complete 0.1.35 source tree and assets are synchronized to GitHub main.\\n"
            "Repository: https://github.com/idzelenski/wherehekeepsyou\\n"
            "Branch main is the authoritative current project, not just a patch or ZIP pointer.\\n"
            "## GitHub source synchronization — COMPLETE\\n"
        )
        if title in text:
            text = text.replace(title, title + status, 1)
        else:
            text = title + status + "\\n" + text
        summary.write_text(text, encoding="utf-8")
    shutil.rmtree(REPO / ".github/patches", ignore_errors=True)
    for name in [
        ".github/workflows/temporary-user-model-intake.yml",
        ".github/scripts/sync_0_1_35.py",
        "MODEL_INTAKE_TRIGGER.md",
    ]:
        (REPO / name).unlink(missing_ok=True)
    try:
        (REPO / ".github/scripts").rmdir()
    except OSError:
        pass
    run(["git", "config", "user.name", "github-actions[bot]"])
    run(["git", "config", "user.email", "41898282+github-actions[bot]@users.noreply.github.com"])
    run(["git", "add", "-A"])
    if subprocess.run(["git", "diff", "--cached", "--quiet"]).returncode == 0:
        raise SystemExit("No repository changes detected; refusing to claim a sync.")
    run(["git", "commit", "-m", "Sync complete Where He Keeps You 0.1.35 source"])
    # The branch may have advanced while this large source snapshot was validated.
    run(["git", "fetch", "origin", "main"])
    run(["git", "rebase", "origin/main"])
    # Remove the one-time workflow only after rebasing onto the latest main.
    sync_workflow = REPO / ".github/workflows/sync-0.1.35.yml"
    sync_workflow.unlink(missing_ok=True)
    run(["git", "add", "-A"])
    if subprocess.run(["git", "diff", "--cached", "--quiet"]).returncode != 0:
        run(["git", "commit", "-m", "Remove one-time 0.1.35 synchronization workflow"])
    run(["git", "push", "origin", "HEAD:main"])
    print("Pushed complete 0.1.35 project source and assets to main.")

if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in {"prepare", "finalize"}:
        raise SystemExit("Usage: sync_0_1_35.py prepare|finalize")
    prepare() if sys.argv[1] == "prepare" else finalize()
