"""Installs the system programs the BadgeMaxxer streamer needs (Node.js, npm, ffmpeg).

Used by BadgeMaxxer.py right before the streamer starts. Only installs what is missing, asks for
admin/root through the normal OS prompt (UAC on Windows, sudo/pkexec on Linux), and refreshes PATH
afterwards so the streamer can be launched in the same run without restarting the terminal.
"""
from __future__ import annotations

import os
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import uuid
from pathlib import Path
from typing import Callable

Log = Callable[[str, str], None]
Runner = Callable[..., subprocess.CompletedProcess]

NODESOURCE_MAJOR = "24"
WIN_NODE_ID = "OpenJS.NodeJS.LTS"
WIN_FFMPEG_ID = "Gyan.FFmpeg"
MANUAL_HELP = {
    "node": "Node.js: https://nodejs.org (LTS)",
    "npm": "npm comes with Node.js: https://nodejs.org (LTS)",
    "ffmpeg": "ffmpeg with libx264: https://ffmpeg.org/download.html (Fedora: ffmpeg from RPM Fusion instead of ffmpeg-free, openSUSE: ffmpeg from Packman)",
}


def _runs(cmd: list[str]) -> bool:
    try:
        return subprocess.run(cmd, capture_output=True, timeout=30).returncode == 0
    except Exception:
        return False


def _node_version() -> tuple[int, ...] | None:
    node = shutil.which("node")
    if not node:
        return None
    try:
        done = subprocess.run([node, "--version"], capture_output=True, text=True, timeout=15)
    except Exception:
        return None
    if done.returncode != 0:
        return None
    try:
        return tuple(int(p) for p in done.stdout.strip().lstrip("v").split(".")[:3])
    except ValueError:
        return ()


def missing(node_min: tuple[int, int]) -> list[str]:
    need: list[str] = []
    version = _node_version()
    # a node that is on PATH but does not start is reported by the caller, installing over it does not help
    if (version is None and not shutil.which("node")) or (version and version[:2] < tuple(node_min)):
        need.append("node")
    elif version is not None and not shutil.which("npm"):
        need.append("npm")
    ffmpeg = os.environ.get("FFMPEG_PATH") or shutil.which("ffmpeg")
    if not ffmpeg or not _runs([ffmpeg, "-version"]):
        need.append("ffmpeg")
    return need


def refresh_path() -> None:
    parts = [p for p in os.environ.get("PATH", "").split(os.pathsep) if p]
    extra: list[str] = []
    if os.name == "nt":
        try:
            import winreg
            for root, sub in ((winreg.HKEY_LOCAL_MACHINE, r"SYSTEM\CurrentControlSet\Control\Session Manager\Environment"),
                              (winreg.HKEY_CURRENT_USER, "Environment")):
                try:
                    with winreg.OpenKey(root, sub) as key:
                        value, _ = winreg.QueryValueEx(key, "Path")
                    extra += [os.path.expandvars(p) for p in str(value).split(";") if p]
                except OSError:
                    pass
        except ImportError:
            pass
        local = os.environ.get("LOCALAPPDATA", "")
        extra += [r"C:\Program Files\nodejs", r"C:\ProgramData\chocolatey\bin"]
        if local:
            extra.append(os.path.join(local, "Microsoft", "WinGet", "Links"))
    else:
        extra += ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin"]
    seen = {p.lower() if os.name == "nt" else p for p in parts}
    for p in extra:
        key = p.lower() if os.name == "nt" else p
        if p and key not in seen and os.path.isdir(p):
            parts.append(p)
            seen.add(key)
    os.environ["PATH"] = os.pathsep.join(parts)


def _run(runner: Runner | None, label: str, cmd: list[str], **kwargs) -> subprocess.CompletedProcess:
    if runner is not None:
        return runner(label, cmd, **kwargs)
    kwargs.pop("parser", None)
    kwargs.pop("watch_file", None)
    return subprocess.run(cmd, **kwargs)


def _log_tail(log: Log, done: subprocess.CompletedProcess) -> None:
    lines = [ln.strip() for ln in (done.stdout or "").splitlines() if ln.strip() and not ln.startswith(("dlstatus:", "pmstatus:"))]
    for line in lines[-3:]:
        log("info", line)


def _set(loader, frac: float, sub: str = "") -> None:
    loader.indeterminate = False
    loader.pct = max(loader.pct, min(frac, 0.99))
    if sub:
        loader.sub = sub


_APT_STATUS = re.compile(r"^(dlstatus|pmstatus):[^:]*:([\d.]+):(.*)$")


def parse_apt(line: str, loader) -> None:
    m = _APT_STATUS.match(line)
    if m:
        frac = float(m.group(2)) / 100
        _set(loader, frac * 0.5 if m.group(1) == "dlstatus" else 0.5 + frac * 0.5, m.group(3).strip())


_COUNTER = re.compile(r"^\(\s*(\d+)/(\d+)\)\s+((?:installing|upgrading)\b.*)$", re.I)


def parse_counter(line: str, loader) -> None:
    m = _COUNTER.match(line)
    if m:
        _set(loader, (int(m.group(1)) - 1) / int(m.group(2)), m.group(3))


_DNF_DOWNLOAD = re.compile(r"^(?:\((\d+)/(\d+)\):|\[(\d+)/(\d+)\](?!\s+(?:installing|upgrading)\b))\s*(\S+)", re.I)
_DNF_INSTALL = re.compile(r"^(?:\[(\d+)/(\d+)\]\s+(?:installing|upgrading)\b\s*(\S*)|(?:installing|upgrading)\s*:\s*(\S+).*?\s(\d+)/(\d+)\s*$)", re.I)


def parse_dnf(line: str, loader) -> None:
    m = _DNF_INSTALL.match(line)
    if m:
        n, total = (m.group(1), m.group(2)) if m.group(1) else (m.group(5), m.group(6))
        _set(loader, 0.5 + (int(n) - 1) / int(total) * 0.5, f"installing {m.group(3) or m.group(4) or ''}".strip())
        return
    m = _DNF_DOWNLOAD.match(line)
    if m:
        n, total = (m.group(1), m.group(2)) if m.group(1) else (m.group(3), m.group(4))
        _set(loader, (int(n) - 1) / int(total) * 0.5, f"downloading {m.group(5)}")


def brew_parser(total: int):
    state = {"started": 0, "done": 0}

    def feed(line: str, loader) -> None:
        if line.startswith("==> Installing ") and not line.startswith("==> Installing dependencies for"):
            state["started"] += 1
            sub = line.lstrip("=> ")
        elif line.startswith("🍺") or ("/Cellar/" in line and " files, " in line):
            state["done"] += 1
            sub = ""
        else:
            return
        if total:
            _set(loader, (state["done"] + 0.5 * (state["started"] > state["done"])) / total, sub)

    return feed


def _brew_total(brew: str, pkgs: list[str]) -> int:
    try:
        deps = subprocess.run([brew, "deps", "--formula", "--union", *pkgs], capture_output=True, text=True, timeout=60).stdout.split()
        have = set(subprocess.run([brew, "list", "--formula", "-1"], capture_output=True, text=True, timeout=60).stdout.split())
    except Exception:
        return 0
    return len((set(deps) | set(pkgs)) - have)


_STEP = re.compile(r"^##(STEP|DONE) (\d+)/(\d+)(?: (.+))?$")
_SIZES = re.compile(r"([\d.]+)\s*(KB|MB|GB)\s*/\s*([\d.]+)\s*(KB|MB|GB)", re.I)
_PERCENT = re.compile(r"(\d{1,3})\s*%")
_MB = {"kb": 1 / 1024, "mb": 1.0, "gb": 1024.0}


def windows_parser():
    state = {"i": 0, "n": 1, "inner": 0.0}

    def feed(line: str, loader) -> None:
        m = _STEP.match(line)
        if m:
            state["i"], state["n"] = int(m.group(2)), int(m.group(3))
            if m.group(1) == "STEP":
                state["inner"] = 0.0
                loader.sub = f"{m.group(4)} ({state['i']}/{state['n']})"
            else:
                state["inner"] = 1.0
        elif state["i"]:
            size = _SIZES.search(line)
            pct = _PERCENT.search(line)
            if size and float(size.group(3)) > 0:
                inner = (float(size.group(1)) * _MB[size.group(2).lower()]) / (float(size.group(3)) * _MB[size.group(4).lower()])
            elif pct:
                inner = int(pct.group(1)) / 100
            else:
                return
            state["inner"] = max(state["inner"], min(inner, 0.95))
        else:
            return
        _set(loader, (state["i"] - 1 + state["inner"]) / state["n"])

    return feed


def _is_admin_windows() -> bool:
    try:
        import ctypes
        return bool(ctypes.windll.shell32.IsUserAnAdmin())
    except Exception:
        return False


def _windows_script(need: list[str], log: str) -> str | None:
    want_node = "node" in need
    want_ff = "ffmpeg" in need
    jobs: list[tuple[str, str]] = []
    if shutil.which("winget"):
        flags = "--exact --silent --accept-package-agreements --accept-source-agreements --disable-interactivity"
        if want_node:
            jobs.append(("Node.js", f"winget install --id {WIN_NODE_ID} {flags}"))
        if want_ff:
            jobs.append(("ffmpeg", f"winget install --id {WIN_FFMPEG_ID} {flags}"))
    elif shutil.which("choco"):
        if want_node:
            jobs.append(("Node.js", "choco install nodejs-lts -y"))
        if want_ff:
            jobs.append(("ffmpeg", "choco install ffmpeg -y"))
    if not jobs:
        return None
    body: list[str] = []
    for i, (name, cmd) in enumerate(jobs, 1):
        body += [f"Write-Output '##STEP {i}/{len(jobs)} {name}'", cmd, f"Write-Output '##DONE {i}/{len(jobs)}'"]
    lines = [
        "$ErrorActionPreference = 'Continue'",
        "$log = '" + log.replace("'", "''") + "'",
        "& {",
        *body,
        '} *>&1 | ForEach-Object { "$_"; Add-Content -LiteralPath $log -Value "$_" -Encoding UTF8 }',
        "Start-Sleep -Seconds 2",
    ]
    return "\r\n".join(lines) + "\r\n"


def _install_windows(need: list[str], log: Log, runner: Runner | None = None) -> None:
    if "npm" in need and "node" not in need:
        need = need + ["node"]
    path = Path(tempfile.gettempdir()) / f"bm_deps_{uuid.uuid4().hex}.ps1"
    log_path = path.with_suffix(".log")
    script = _windows_script(need, str(log_path))
    if script is None:
        log("err", "Neither winget nor Chocolatey was found. Install App Installer (winget) from the Microsoft Store, "
                   "or install manually.")
        return
    label = ", ".join(need)
    # Windows PowerShell 5.1 reads a script without BOM as ANSI, which breaks a non-ASCII log path
    path.write_text(script, encoding="utf-8-sig")
    log_path.write_text("", encoding="utf-8")
    progress = {"parser": windows_parser(), "watch_file": str(log_path)}
    try:
        if _is_admin_windows():
            log("info", "Installing (already running as administrator)...")
            _run(runner, label, ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(path)], **progress)
        else:
            log("info", "Windows will ask for administrator permission (UAC). Approve it, an installer window opens.")
            quoted = str(path).replace("'", "''")
            launcher = (f"Start-Process powershell -Verb RunAs -Wait -ArgumentList "
                        f"'-NoProfile','-ExecutionPolicy','Bypass','-File','\"{quoted}\"'")
            _run(runner, label, ["powershell", "-NoProfile", "-Command", launcher], **progress)
    finally:
        for leftover in (path, log_path):
            try:
                leftover.unlink()
            except OSError:
                pass


def _apple_silicon() -> bool:
    try:
        arm64 = subprocess.run(["/usr/sbin/sysctl", "-n", "hw.optional.arm64"], capture_output=True, text=True, timeout=15).stdout.strip()
    except Exception:
        arm64 = ""
    return arm64 == "1" or platform.machine() == "arm64"


def _install_macos(need: list[str], log: Log, runner: Runner | None = None) -> None:
    brew = shutil.which("brew") or next((p for p in ("/opt/homebrew/bin/brew", "/usr/local/bin/brew") if os.path.isfile(p)), "")
    if not brew and not _apple_silicon():
        log("err", "Homebrew does not install on Intel Macs any more. Install Node.js 22.18 or newer from https://nodejs.org and a release "
                   "build of ffmpeg with libx264 (https://ffmpeg.org/download.html), put ffmpeg on your PATH or set FFMPEG_PATH, then "
                   "start Streaming again")
        return
    if not brew:
        log("err", 'Homebrew was not found, BadgeMaxxer uses it to install Node.js and ffmpeg on macOS. Install it from https://brew.sh '
                   '(or run in Terminal: /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"), '
                   'then start Streaming again.')
        return
    if hasattr(os, "geteuid") and os.geteuid() == 0:
        log("err", "Homebrew refuses to run as root. Start BadgeMaxxer as your normal user.")
        return
    pkgs = (["node"] if ("node" in need or "npm" in need) else []) + (["ffmpeg"] if "ffmpeg" in need else [])
    if runner is None:
        log("info", f"brew install {' '.join(pkgs)}")
    parser = brew_parser(_brew_total(brew, pkgs)) if runner is not None else None
    done = _run(runner, ", ".join(pkgs), [brew, "install", *pkgs], parser=parser)
    if done.returncode != 0:
        log("warn", f"brew install {' '.join(pkgs)} failed.")
        _log_tail(log, done)
    # an older node earlier on PATH (e.g. from nodejs.org) would hide the one brew installed
    bindir = os.path.dirname(brew)
    os.environ["PATH"] = os.pathsep.join([bindir] + [p for p in os.environ.get("PATH", "").split(os.pathsep) if p and p != bindir])


def _privilege_prefix() -> list[str] | None:
    if os.geteuid() == 0:
        return []
    for tool in ("sudo", "pkexec", "doas"):
        if shutil.which(tool):
            return [tool]
    return None


def _linux_plan(need: list[str]) -> list[list[list[str]]]:
    want_node = "node" in need or "npm" in need
    want_ff = "ffmpeg" in need
    nodesource_deb = ["bash", "-c", f"set -o pipefail; curl -fsSL https://deb.nodesource.com/setup_{NODESOURCE_MAJOR}.x | bash -"]
    nodesource_rpm = ["bash", "-c", f"set -o pipefail; curl -fsSL https://rpm.nodesource.com/setup_{NODESOURCE_MAJOR}.x | bash -"]
    steps: list[list[list[str]]] = []
    if shutil.which("apt-get"):
        env = ["env", "DEBIAN_FRONTEND=noninteractive"]
        steps.append([[*env, "apt-get", "update"]])
        if want_node:
            steps.append([[*env, "apt-get", "install", "-y", "curl", "ca-certificates"]])
            steps.append([nodesource_deb])
            steps.append([[*env, "apt-get", "install", "-y", "nodejs"]])
        if want_ff:
            steps.append([[*env, "apt-get", "install", "-y", "ffmpeg"]])
    elif shutil.which("dnf") or shutil.which("yum"):
        pm = "dnf" if shutil.which("dnf") else "yum"
        if want_node:
            steps.append([[pm, "install", "-y", "curl", "ca-certificates"]])
            steps.append([nodesource_rpm])
            steps.append([[pm, "install", "-y", "nodejs"]])
        if want_ff:
            steps.append([[pm, "install", "-y", "ffmpeg"]])
    elif shutil.which("pacman"):
        pk = (["nodejs", "npm"] if want_node else []) + (["ffmpeg"] if want_ff else [])
        steps.append([["pacman", "-Syu", "--noconfirm", "--needed", *pk]])
    elif shutil.which("zypper"):
        pk = (["nodejs24", "npm24"] if want_node else []) + (["ffmpeg"] if want_ff else [])
        steps.append([["zypper", "--non-interactive", "install", *pk]])
        if want_node:
            steps[-1].append(["zypper", "--non-interactive", "install", *[p for p in pk if "node" not in p and "npm" not in p], "nodejs", "npm"])
    elif shutil.which("apk"):
        pk = (["nodejs", "npm"] if want_node else []) + (["ffmpeg"] if want_ff else [])
        steps.append([["apk", "add", *pk]])
    return steps


_LINUX_PARSERS = {"apt-get": parse_apt, "apk": parse_counter, "zypper": parse_counter,
                  "dnf": parse_dnf, "yum": parse_dnf}


def _with_progress(cmd: list[str]):
    for i, arg in enumerate(cmd):
        parser = _LINUX_PARSERS.get(arg)
        if parser:
            if arg == "apt-get":
                cmd = [*cmd[:i + 1], "-o", "APT::Status-Fd=1", *cmd[i + 1:]]
            return cmd, parser
    return cmd, None


def upgrade_note() -> str:
    """Said before the install question: on Arch the install is a full system update."""
    if sys.platform.startswith("linux") and shutil.which("pacman") and not any(shutil.which(t) for t in ("apt-get", "dnf", "yum")):
        return "Arch: the install runs pacman -Syu, which updates every package on this system, Arch does not support installing without it."
    return ""


def _install_linux(need: list[str], log: Log, runner: Runner | None = None) -> None:
    steps = _linux_plan(need)
    if not steps:
        log("err", "No supported package manager found (apt, dnf/yum, pacman, zypper, apk).")
        return
    prefix = _privilege_prefix()
    if prefix is None:
        log("err", "Root is needed but neither sudo, pkexec nor doas exists. Run BadgeMaxxer as root or install manually.")
        return
    if prefix:
        times = " in this terminal." if prefix[0] == "sudo" else (f" once per step ({len(steps)} steps)." if len(steps) > 1 else ".")
        log("info", f"Using {prefix[0]}, it may ask for your password{times}")
    if prefix == ["sudo"] and subprocess.run(["sudo", "-v"]).returncode != 0:
        log("err", "sudo failed (wrong password or no sudo rights), nothing was installed.")
        return
    label = ", ".join(need)
    for n, alternatives in enumerate(steps, 1):
        ok = False
        for cmd in alternatives:
            if runner is None:
                log("info", " ".join(cmd) if cmd[0] != "bash" else cmd[-1])
            run_cmd, parser = _with_progress(cmd) if runner is not None else (cmd, None)
            done = _run(runner, f"{label} ({n}/{len(steps)})", prefix + run_cmd, parser=parser)
            if done.returncode == 0:
                ok = True
                break
        if not ok:
            log("warn", "A step failed, continuing to see whether the programs are available anyway.")
            _log_tail(log, done)


def install(need: list[str], log: Log, runner: Runner | None = None) -> None:
    if sys.platform == "win32":
        _install_windows(need, log, runner)
    elif sys.platform == "darwin":
        _install_macos(need, log, runner)
    else:
        _install_linux(need, log, runner)
    refresh_path()


def manual_help(names: list[str]) -> list[str]:
    return [MANUAL_HELP[n] for n in names if n in MANUAL_HELP]

# ---------------------------------------------------------------------------
# Official Discord bot runtime bootstrap
#
# This is deliberately separate from install()/missing(), which belong to the
# retired user-account streamer path. The official bot launcher calls only
# ensure_official_bot_runtime(); it never reads or accepts a Discord user token.
# ---------------------------------------------------------------------------

OFFICIAL_BOT_NODE_VERSION = "24.24.0"
OFFICIAL_BOT_NODE_MIN = (24, 17)
OFFICIAL_BOT_NODE_SHA256 = {
    "x64": "97cde0e6f2bfc44422cdb37ea507ca06f257b8bd70852ee532d44684e46561fc",
    "arm64": "e182bd1026a6811c5ef22d8380dcc0bbb78006f752ee911f830f9b418e0da22f",
}
OFFICIAL_BOT_FFMPEG_VERSION = "9.1"
OFFICIAL_BOT_FFMPEG_URL = (
    "https://github.com/GyanD/codexffmpeg/releases/download/9.1/"
    "ffmpeg-9.1-essentials_build.zip"
)
OFFICIAL_BOT_FFMPEG_SHA256 = (
    "b9bbbb3acece000cbeec994f856649354e52c773807841e78908374b24d658fd"
)


def runtime_temp_paths(temp_root: str | os.PathLike | None = None) -> dict[str, Path]:
    """Return isolated download/cache/log directories beneath the OS temp folder."""
    configured_root = os.environ.get("BADGEMAXXER_TEMP_ROOT")
    if temp_root is not None:
        root = Path(temp_root) / "BadgeMaxxer" / "official-bot"
    elif configured_root:
        root = Path(configured_root)
    else:
        base = Path(os.environ.get("TEMP") or os.environ.get("TMPDIR") or tempfile.gettempdir())
        root = base / "BadgeMaxxer" / "official-bot"
    return {
        "root": root,
        "downloads": root / "downloads",
        "cache": root / "cache",
        "logs": root / "logs",
    }


def prepare_runtime_temp_environment(
    temp_root: str | os.PathLike | None = None,
) -> dict[str, Path]:
    """Create temp-only working folders and direct pip/npm temp data to them."""
    import tempfile as _tempfile

    paths = runtime_temp_paths(temp_root)
    for folder in paths.values():
        folder.mkdir(parents=True, exist_ok=True)

    temp_value = str(paths["root"])
    os.environ["BADGEMAXXER_TEMP_ROOT"] = temp_value
    os.environ["TEMP"] = temp_value
    os.environ["TMP"] = temp_value
    os.environ["TMPDIR"] = temp_value
    _tempfile.tempdir = temp_value

    pip_cache = paths["cache"] / "pip"
    npm_cache = paths["cache"] / "npm"
    npm_logs = paths["logs"] / "npm"
    for folder in (pip_cache, npm_cache, npm_logs):
        folder.mkdir(parents=True, exist_ok=True)

    os.environ["PIP_CACHE_DIR"] = str(pip_cache)
    os.environ["npm_config_cache"] = str(npm_cache)
    os.environ["npm_config_logs_dir"] = str(npm_logs)
    os.environ["npm_config_loglevel"] = "silent"
    os.environ["npm_config_update_notifier"] = "false"
    os.environ["npm_config_audit"] = "false"
    os.environ["npm_config_fund"] = "false"
    return paths


def merge_path_entries(
    current: str,
    additions: list[str] | tuple[str, ...],
    *,
    pathsep: str | None = None,
    case_insensitive: bool | None = None,
) -> str:
    """Append paths once, preserving order and handling Windows case-insensitivity."""
    sep = pathsep or os.pathsep
    insensitive = os.name == "nt" if case_insensitive is None else case_insensitive

    def key(value: str) -> str:
        value = os.path.normpath(value.strip().strip('"'))
        return value.casefold() if insensitive else value

    parts = [part for part in current.split(sep) if part.strip()]
    seen = {key(part) for part in parts}
    for item in additions:
        value = str(item).strip().strip('"')
        if not value:
            continue
        normalized = key(value)
        if normalized not in seen:
            parts.append(value)
            seen.add(normalized)
    return sep.join(parts)


def _safe_zip_member(name: str):
    """Normalize a ZIP member and reject absolute paths and traversal."""
    from pathlib import PurePosixPath

    normalized = name.replace("\\", "/")
    member = PurePosixPath(normalized)
    if (
        member.is_absolute()
        or not member.parts
        or any(part in ("", ".", "..") for part in member.parts)
        or ":" in member.parts[0]
    ):
        raise ValueError(f"unsafe archive member: {name!r}")
    return member


def _sha256_file(path: Path) -> str:
    import hashlib

    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _download_verified(url: str, destination: Path, expected_sha256: str) -> Path:
    """Download a pinned binary into TEMP and verify it before it can be extracted."""
    import urllib.request

    destination.parent.mkdir(parents=True, exist_ok=True)
    if destination.is_file() and _sha256_file(destination) == expected_sha256:
        return destination

    partial = destination.with_suffix(destination.suffix + ".part")
    partial.unlink(missing_ok=True)
    request = urllib.request.Request(
        url,
        headers={"User-Agent": "BadgeMaxxer-official-bot-bootstrap/1.0"},
    )
    try:
        with urllib.request.urlopen(request, timeout=60) as response, partial.open("wb") as output:
            while True:
                block = response.read(1024 * 1024)
                if not block:
                    break
                output.write(block)
        actual = _sha256_file(partial)
        if actual.lower() != expected_sha256.lower():
            raise RuntimeError(
                f"SHA-256 verification failed for {destination.name}: "
                f"expected {expected_sha256}, received {actual}"
            )
        partial.replace(destination)
        return destination
    except Exception:
        partial.unlink(missing_ok=True)
        raise


def _write_process_log(log_path: Path, command: list[str], done) -> None:
    log_path.parent.mkdir(parents=True, exist_ok=True)
    with log_path.open("w", encoding="utf-8", errors="replace") as stream:
        stream.write("Command: " + subprocess.list2cmdline([str(x) for x in command]) + "\n")
        stream.write(f"Exit code: {done.returncode}\n\n")
        if done.stdout:
            stream.write("[stdout]\n" + done.stdout + "\n")
        if done.stderr:
            stream.write("[stderr]\n" + done.stderr + "\n")


def _run_logged(
    command: list[str],
    log_path: Path,
    *,
    env: dict[str, str] | None = None,
    timeout: int = 1800,
    cwd: str | os.PathLike | None = None,
) -> subprocess.CompletedProcess:
    done = subprocess.run(
        [str(part) for part in command],
        cwd=str(cwd) if cwd is not None else None,
        env=env or os.environ.copy(),
        capture_output=True,
        text=True,
        errors="replace",
        timeout=timeout,
        check=False,
    )
    _write_process_log(log_path, command, done)
    if done.returncode != 0:
        raise RuntimeError(
            f"Dependency command failed (exit {done.returncode}). "
            f"Detailed output is in the temporary log: {log_path}"
        )
    return done


def install_python_requirements(
    requirements_file: str | os.PathLike,
    *,
    python_executable: str | os.PathLike | None = None,
    temp_root: str | os.PathLike | None = None,
) -> Path:
    """Install a requirements file quietly, keeping pip cache/logs under TEMP."""
    paths = prepare_runtime_temp_environment(temp_root)
    requirements = Path(requirements_file).resolve()
    if not requirements.is_file():
        raise FileNotFoundError(f"requirements file not found: {requirements}")
    python = str(python_executable or sys.executable)
    command = [
        python, "-m", "pip", "install",
        "--quiet", "--disable-pip-version-check", "--no-warn-script-location",
        "--cache-dir", str(paths["cache"] / "pip"),
        "--log", str(paths["logs"] / "pip-install.log"),
        "-r", str(requirements),
    ]
    _run_logged(command, paths["logs"] / "pip-command.log", env=os.environ.copy())
    return paths["logs"] / "pip-install.log"


def _windows_tools_dir() -> Path:
    base = os.environ.get("LOCALAPPDATA")
    if base:
        return Path(base) / "BadgeMaxxer" / "tools"
    return Path.home() / "AppData" / "Local" / "BadgeMaxxer" / "tools"


def _windows_architecture() -> str:
    machine = platform.machine().lower()
    if machine in ("amd64", "x86_64", "x64"):
        return "x64"
    if machine in ("arm64", "aarch64"):
        return "arm64"
    raise RuntimeError(
        f"Automatic official-bot runtime installation does not support Windows architecture {platform.machine()!r}."
    )


def _node_version_from_executable(executable: Path) -> tuple[int, ...] | None:
    try:
        done = subprocess.run(
            [str(executable), "--version"],
            capture_output=True, text=True, timeout=15, check=False,
        )
        if done.returncode != 0:
            return None
        return tuple(int(part) for part in done.stdout.strip().lstrip("v").split(".")[:3])
    except (OSError, ValueError, subprocess.SubprocessError):
        return None


def _install_windows_node(paths: dict[str, Path]) -> tuple[Path, Path]:
    import zipfile

    arch = _windows_architecture()
    tools = _windows_tools_dir()
    destination = tools / "node" / OFFICIAL_BOT_NODE_VERSION / arch
    node_exe = destination / "node.exe"
    npm_cli = destination / "node_modules" / "npm" / "bin" / "npm-cli.js"

    # Prefer a compatible system Node only when its matching npm CLI is present.
    system_node = shutil.which("node")
    if system_node:
        system_path = Path(system_node)
        version = _node_version_from_executable(system_path)
        system_npm_cli = system_path.parent / "node_modules" / "npm" / "bin" / "npm-cli.js"
        if version and version[:2] >= OFFICIAL_BOT_NODE_MIN and system_npm_cli.is_file():
            return system_path, system_npm_cli

    if not (node_exe.is_file() and npm_cli.is_file()):
        filename = f"node-v{OFFICIAL_BOT_NODE_VERSION}-win-{arch}.zip"
        url = f"https://nodejs.org/dist/v{OFFICIAL_BOT_NODE_VERSION}/{filename}"
        archive = _download_verified(
            url,
            paths["downloads"] / filename,
            OFFICIAL_BOT_NODE_SHA256[arch],
        )
        staging = paths["downloads"] / f"node-extract-{arch}"
        shutil.rmtree(staging, ignore_errors=True)
        staging.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(archive) as bundle:
            members = bundle.infolist()
            for item in members:
                _safe_zip_member(item.filename)
            bundle.extractall(staging)

        source = staging / f"node-v{OFFICIAL_BOT_NODE_VERSION}-win-{arch}"
        if not (source / "node.exe").is_file():
            candidates = [p for p in staging.iterdir() if p.is_dir()]
            source = candidates[0] if len(candidates) == 1 else source
        if not (source / "node.exe").is_file():
            raise RuntimeError("The verified Node.js archive did not contain node.exe.")

        destination.parent.mkdir(parents=True, exist_ok=True)
        replacement = destination.with_name(destination.name + ".new")
        shutil.rmtree(replacement, ignore_errors=True)
        shutil.copytree(source, replacement)
        shutil.rmtree(destination, ignore_errors=True)
        replacement.replace(destination)

    if not (node_exe.is_file() and npm_cli.is_file()):
        raise RuntimeError("Node.js or its bundled npm CLI is missing after installation.")
    version = _node_version_from_executable(node_exe)
    if not version or version[:2] < OFFICIAL_BOT_NODE_MIN:
        raise RuntimeError("The installed Node.js version does not meet the official bot runtime requirement.")
    return node_exe, npm_cli


def _install_windows_ffmpeg(paths: dict[str, Path]) -> Path:
    import zipfile

    # Gyan's pinned essentials ZIP is x64; Windows on ARM can run it through
    # the OS x64-emulation layer. Verification below fails clearly if unavailable.
    tools = _windows_tools_dir()
    destination = tools / "ffmpeg" / OFFICIAL_BOT_FFMPEG_VERSION
    bin_dir = destination / "bin"
    ffmpeg_exe = bin_dir / "ffmpeg.exe"
    if ffmpeg_exe.is_file():
        try:
            if subprocess.run(
                [str(ffmpeg_exe), "-version"],
                capture_output=True, timeout=15, check=False,
            ).returncode == 0:
                return ffmpeg_exe
        except OSError:
            pass

    filename = f"ffmpeg-{OFFICIAL_BOT_FFMPEG_VERSION}-essentials_build.zip"
    archive = _download_verified(
        OFFICIAL_BOT_FFMPEG_URL,
        paths["downloads"] / filename,
        OFFICIAL_BOT_FFMPEG_SHA256,
    )
    staging = paths["downloads"] / f"ffmpeg-extract-{OFFICIAL_BOT_FFMPEG_VERSION}"
    shutil.rmtree(staging, ignore_errors=True)
    staging.mkdir(parents=True, exist_ok=True)
    expected_root = f"ffmpeg-{OFFICIAL_BOT_FFMPEG_VERSION}-essentials_build/bin/"
    wanted = ("ffmpeg.exe", "ffprobe.exe", "ffplay.exe")
    with zipfile.ZipFile(archive) as bundle:
        names = set(bundle.namelist())
        for name in names:
            _safe_zip_member(name)
        for executable in wanted:
            member = expected_root + executable
            if member not in names:
                raise RuntimeError(f"FFmpeg archive is missing {executable}.")
            with bundle.open(member) as source, (staging / executable).open("wb") as target:
                shutil.copyfileobj(source, target)

    destination.parent.mkdir(parents=True, exist_ok=True)
    replacement = destination.with_name(destination.name + ".new")
    shutil.rmtree(replacement, ignore_errors=True)
    replacement.mkdir(parents=True, exist_ok=True)
    shutil.copytree(staging, replacement / "bin")
    shutil.rmtree(destination, ignore_errors=True)
    replacement.replace(destination)

    if not ffmpeg_exe.is_file():
        raise RuntimeError("FFmpeg was not installed correctly.")
    done = subprocess.run(
        [str(ffmpeg_exe), "-version"],
        capture_output=True, text=True, timeout=20, check=False,
    )
    if done.returncode != 0:
        raise RuntimeError("The installed FFmpeg executable did not start.")
    return ffmpeg_exe


def _persist_windows_user_path(entries: list[str], ffmpeg_exe: Path | None = None) -> None:
    """Persist only this user's PATH; no machine-wide environment changes or elevation."""
    if os.name != "nt":
        return
    import winreg

    with winreg.CreateKeyEx(
        winreg.HKEY_CURRENT_USER, "Environment", 0,
        winreg.KEY_QUERY_VALUE | winreg.KEY_SET_VALUE,
    ) as key:
        try:
            current, value_type = winreg.QueryValueEx(key, "Path")
        except OSError:
            current, value_type = "", winreg.REG_EXPAND_SZ
        updated = merge_path_entries(
            ";".join(entries), str(current).split(";"),
            pathsep=";", case_insensitive=True
        )
        winreg.SetValueEx(
            key, "Path", 0,
            value_type if value_type in (winreg.REG_SZ, winreg.REG_EXPAND_SZ) else winreg.REG_EXPAND_SZ,
            updated,
        )
        if ffmpeg_exe is not None:
            winreg.SetValueEx(key, "FFMPEG_PATH", 0, winreg.REG_SZ, str(ffmpeg_exe))

    # Notify already-running Windows shells/apps. The current process is updated separately.
    try:
        import ctypes
        HWND_BROADCAST = 0xFFFF
        WM_SETTINGCHANGE = 0x001A
        SMTO_ABORTIFHUNG = 0x0002
        ctypes.windll.user32.SendMessageTimeoutW(
            HWND_BROADCAST, WM_SETTINGCHANGE, 0, "Environment",
            SMTO_ABORTIFHUNG, 5000, None,
        )
    except Exception:
        pass


def _quiet_package_runner(paths: dict[str, Path]):
    counter = {"value": 0}

    def run(label: str, command: list[str], **kwargs):
        counter["value"] += 1
        parser = kwargs.pop("parser", None)
        kwargs.pop("watch_file", None)
        timeout = kwargs.pop("timeout", 1800)
        # Package-manager output is captured into TEMP, not printed to the terminal.
        done = subprocess.run(
            command,
            capture_output=True,
            text=True,
            errors="replace",
            timeout=timeout,
            env=os.environ.copy(),
            check=False,
        )
        safe_label = re.sub(r"[^A-Za-z0-9._-]+", "-", label).strip("-") or "packages"
        _write_process_log(
            paths["logs"] / f"system-install-{counter['value']}-{safe_label}.log",
            command,
            done,
        )
        return done

    return run


def ensure_official_bot_runtime(
    bot_dir: str | os.PathLike,
    *,
    include_ffmpeg: bool = True,
    temp_root: str | os.PathLike | None = None,
) -> dict[str, str]:
    """
    Prepare the independent official Discord bot runtime.

    On Windows, Node.js and FFmpeg are downloaded as checksum-pinned portable
    archives into TEMP, installed per-user under LOCALAPPDATA, and added to
    both this process PATH and the user's persistent PATH. npm cache and logs
    stay under TEMP. No UAC elevation or machine-wide writes are used.
    """
    paths = prepare_runtime_temp_environment(temp_root)
    bot_path = Path(bot_dir).resolve()
    if not (bot_path / "package.json").is_file():
        raise FileNotFoundError(f"official bot package.json not found: {bot_path / 'package.json'}")

    ffmpeg_exe: Path | None = None
    if os.name == "nt":
        node_exe, npm_cli = _install_windows_node(paths)
        path_entries = [str(node_exe.parent)]
        if include_ffmpeg:
            ffmpeg_exe = _install_windows_ffmpeg(paths)
            path_entries.insert(0, str(ffmpeg_exe.parent))
        os.environ["PATH"] = merge_path_entries(
            os.pathsep.join(path_entries),
            os.environ.get("PATH", "").split(os.pathsep),
            pathsep=os.pathsep,
            case_insensitive=True,
        )
        if ffmpeg_exe is not None:
            os.environ["FFMPEG_PATH"] = str(ffmpeg_exe)
        _persist_windows_user_path(path_entries, ffmpeg_exe)
        npm_command = [
            str(node_exe), str(npm_cli), "install",
            "--prefix", str(bot_path),
            "--cache", str(paths["cache"] / "npm"),
            "--logs-dir", str(paths["logs"] / "npm"),
            "--no-audit", "--no-fund", "--ignore-scripts", "--silent",
        ]
    else:
        # Keep the existing distro/Homebrew installers for non-Windows hosts.
        # Their subprocess output and npm cache/log files are redirected to TEMP.
        if sys.platform == "darwin":
            os.environ["HOMEBREW_CACHE"] = str(paths["cache"] / "homebrew")
            os.environ["HOMEBREW_LOGS"] = str(paths["logs"] / "homebrew")
        (paths["cache"] / "homebrew").mkdir(parents=True, exist_ok=True)
        (paths["logs"] / "homebrew").mkdir(parents=True, exist_ok=True)

        if shutil.which("pacman"):
            raise RuntimeError(
                "Automatic package installation is disabled on Arch Linux because pacman -Syu "
                "would upgrade the whole system. Install Node.js 24.17+ and FFmpeg with your "
                "normal package-maintenance workflow, then rerun the bot launcher."
            )
        need = missing(OFFICIAL_BOT_NODE_MIN)
        detected_node = _node_version()
        if detected_node is None or detected_node[:2] < OFFICIAL_BOT_NODE_MIN:
            need.append("node")
        if not include_ffmpeg:
            need = [item for item in need if item != "ffmpeg"]
        if include_ffmpeg:
            ffmpeg = os.environ.get("FFMPEG_PATH") or shutil.which("ffmpeg")
            if not ffmpeg or not _runs([ffmpeg, "-version"]):
                need.append("ffmpeg")
        need = list(dict.fromkeys(need))
        if need:
            install(need, lambda *_args: None, runner=_quiet_package_runner(paths))
        refresh_path()
        node_path = shutil.which("node")
        if not node_path:
            raise RuntimeError("Node.js 24.17 or newer is required for the official Discord bot.")
        node_exe = Path(node_path)
        npm_path = shutil.which("npm")
        if not npm_path:
            raise RuntimeError("npm was not found after the Node.js installation.")
        npm_command = [
            npm_path, "install",
            "--prefix", str(bot_path),
            "--cache", str(paths["cache"] / "npm"),
            "--logs-dir", str(paths["logs"] / "npm"),
            "--no-audit", "--no-fund", "--ignore-scripts", "--silent",
        ]
        if include_ffmpeg:
            ffmpeg_value = os.environ.get("FFMPEG_PATH") or shutil.which("ffmpeg")
            ffmpeg_exe = Path(ffmpeg_value) if ffmpeg_value else None

    _run_logged(
        npm_command,
        paths["logs"] / "npm-install-command.log",
        env=os.environ.copy(),
        timeout=900,
        cwd=bot_path,
    )

    node_version = subprocess.run(
        [str(node_exe), "--version"],
        capture_output=True, text=True, timeout=15, check=False,
    )
    if node_version.returncode != 0:
        raise RuntimeError("The installed Node.js executable failed its final verification.")
    try:
        version = tuple(int(part) for part in node_version.stdout.strip().lstrip("v").split(".")[:2])
    except ValueError as exc:
        raise RuntimeError("The installed Node.js version could not be parsed.") from exc
    if version < OFFICIAL_BOT_NODE_MIN:
        raise RuntimeError(
            f"Node.js {node_version.stdout.strip()} is too old; "
            f"{OFFICIAL_BOT_NODE_MIN[0]}.{OFFICIAL_BOT_NODE_MIN[1]} or newer is required."
        )
    if include_ffmpeg:
        ffmpeg_value = str(ffmpeg_exe) if ffmpeg_exe is not None else (os.environ.get("FFMPEG_PATH") or shutil.which("ffmpeg"))
        if not ffmpeg_value:
            raise RuntimeError("FFmpeg installation did not complete and no FFmpeg executable is available.")
        ffmpeg_check = subprocess.run(
            [ffmpeg_value, "-version"],
            capture_output=True, text=True, timeout=20, check=False,
        )
        if ffmpeg_check.returncode != 0:
            raise RuntimeError("The installed FFmpeg executable failed its final verification.")
        ffmpeg_exe = Path(ffmpeg_value)

    return {
        "node": str(node_exe),
        "node_version": node_version.stdout.strip(),
        "npm_cache": str(paths["cache"] / "npm"),
        "logs": str(paths["logs"]),
        "temp": str(paths["root"]),
        "ffmpeg": str(ffmpeg_exe) if ffmpeg_exe is not None else "",
    }
