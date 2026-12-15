#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

STATE_DIR = Path.home() / ".local" / "state" / "theme"
STATE_FILE = STATE_DIR / "state.json"
GHOSTTY_THEME_FILE = STATE_DIR / "ghostty.conf"
TMUX_THEME_FILE = STATE_DIR / "tmux.conf"
NVIM_STATE_FILE = Path.home() / ".local" / "state" / "nvim" / "colorscheme"
VSCODE_SETTINGS_FILE = (
    Path.home() / "Library" / "Application Support" / "Code" / "User" / "settings.json"
    if sys.platform == "darwin"
    else Path.home() / ".config" / "Code" / "User" / "settings.json"
)

DEFAULT_DARK_THEME = "vscode"
DEFAULT_LIGHT_THEME = "vscode-light"
DARK_GHOSTTY_FOREGROUND = "#858585"

MACOS_ACCENTS = {
    "red": (0, "1.000000 0.733333 0.721569 Red"),
    "yellow": (2, "1.000000 0.937255 0.690196 Yellow"),
    "green": (3, "0.752941 0.964706 0.678431 Green"),
    "blue": (4, "0.698039 0.843137 1.000000 Blue"),
    "graphite": (-1, "0.847059 0.847059 0.862745 Graphite"),
}

THEMES = {
    "ashen": {
        "mode": "dark",
        "ghostty": "ashen",
        "tmux_accent": "red",
        "nvim": "ashen",
        "vscode": "Ashen Theme",
    },
    "vscode": {
        "mode": "dark",
        "ghostty": "Dark Modern",
        "tmux_accent": "blue",
        "nvim": "vscode",
        "vscode": "Default Dark Modern",
    },
    "tokyonight-night": {
        "mode": "dark",
        "ghostty": "TokyoNight Night",
        "tmux_accent": "blue",
        "nvim": "tokyonight-night",
        "vscode": "Tokyo Night",
    },
    "tokyonight-storm": {
        "mode": "dark",
        "ghostty": "TokyoNight Storm",
        "tmux_accent": "blue",
        "nvim": "tokyonight-storm",
        "vscode": "Tokyo Night Storm",
    },
    "tokyonight-moon": {
        "mode": "dark",
        "ghostty": "TokyoNight Moon",
        "tmux_accent": "blue",
        "nvim": "tokyonight-moon",
        "vscode": "Tokyo Night",
    },
    "monoglow-z": {
        "mode": "dark",
        "ghostty": "monoglow-z",
        "tmux_accent": "green",
        "nvim": "monoglow-z",
        "vscode": None,
    },
    "monoglow-lack": {
        "mode": "dark",
        "ghostty": "monoglow-lack",
        "tmux_accent": "green",
        "nvim": "monoglow-lack",
        "vscode": None,
    },
    "monoglow-void": {
        "mode": "dark",
        "ghostty": "monoglow-void",
        "tmux_accent": "green",
        "nvim": "monoglow-void",
        "vscode": None,
    },
    "vesper": {
        "mode": "dark",
        "ghostty": "Vesper",
        "tmux_accent": "yellow",
        "nvim": "vesper",
        "vscode": None,
    },
    "github-dark": {
        "mode": "dark",
        "ghostty": "GitHub Dark Default",
        "tmux_accent": "blue",
        "nvim": "github_dark_default",
        "vscode": None,
    },
    "github-light": {
        "mode": "light",
        "ghostty": "GitHub Light Default",
        "tmux_accent": "blue",
        "nvim": "github_light_default",
        "vscode": "Default Light Modern",
    },
    "monoglow-light": {
        "mode": "light",
        "ghostty": "monoglow-light",
        "tmux_accent": "green",
        "nvim": "monoglow-light",
        "vscode": None,
    },
    "vscode-light": {
        "mode": "light",
        "ghostty": "GitHub Light Default",
        "tmux_accent": "blue",
        "nvim": "vscode-light",
        "vscode": "Default Light Modern",
    },
}


def load_state() -> dict:
    if STATE_FILE.exists():
        try:
            return json.loads(STATE_FILE.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            pass
    return {
        "current": None,
        "ghostty_dark": THEMES[DEFAULT_DARK_THEME]["ghostty"],
        "ghostty_light": THEMES[DEFAULT_LIGHT_THEME]["ghostty"],
    }


def save_state(state: dict) -> None:
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    STATE_FILE.write_text(json.dumps(state, indent=2) + "\n", encoding="utf-8")


def apply_ghostty(profile: dict, state: dict) -> bool:
    if profile["mode"] == "dark":
        state["ghostty_dark"] = profile["ghostty"]
    else:
        state["ghostty_light"] = profile["ghostty"]

    dark_name = state.get("ghostty_dark", THEMES[DEFAULT_DARK_THEME]["ghostty"])
    light_name = state.get("ghostty_light", THEMES[DEFAULT_LIGHT_THEME]["ghostty"])

    lines = [f"theme = dark:{dark_name}, light:{light_name}"]
    if profile["mode"] == "dark":
        lines.append(f"foreground = {DARK_GHOSTTY_FOREGROUND}")

    STATE_DIR.mkdir(parents=True, exist_ok=True)
    GHOSTTY_THEME_FILE.write_text("\n".join(lines) + "\n", encoding="utf-8")

    if sys.platform == "darwin":
        script = (
            'tell application "System Events" to tell process "Ghostty" to '
            'click menu item "Reload Configuration" of menu "Ghostty" of menu bar 1'
        )
        res = subprocess.run(
            ["osascript", "-e", script],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=3,
        )
        return res.returncode == 0

    res = subprocess.run(
        ["pkill", "-USR2", "-x", "ghostty"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return res.returncode == 0


def apply_tmux(accent: str) -> None:
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    content = "\n".join([
        f"%hidden ACCENT={accent}",
        'set -g status-style "bg=default fg=${ACCENT}"',
        'set -g status-left "#[fg=#{?client_prefix,black,terminal},bg=#{?client_prefix,${ACCENT},default},bold] #S #[nobold]#{?@is_project,,#[fg=default,bg=default] #{b:pane_current_path} }#[default] "',
        'set -g copy-mode-current-match-style "bg=${ACCENT},fg=black"',
        'setw -g window-status-current-format "#[fg=${ACCENT},bold][#I:#W]"',
        'set -g pane-active-border-style "fg=${ACCENT}"',
        "",
    ])
    TMUX_THEME_FILE.write_text(content, encoding="utf-8")

    if shutil.which("tmux"):
        subprocess.run(
            ["tmux", "source-file", str(TMUX_THEME_FILE)],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )


def apply_nvim(nvim_theme: str) -> None:
    NVIM_STATE_FILE.parent.mkdir(parents=True, exist_ok=True)
    NVIM_STATE_FILE.write_text(nvim_theme + "\n", encoding="utf-8")

    subprocess.run(
        ["pkill", "-USR1", "-x", "nvim"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def apply_vscode(profile: dict) -> str:
    theme_name = profile["vscode"]
    if not theme_name:
        return "skipped (not installed)"
    if not VSCODE_SETTINGS_FILE.exists():
        return "skipped (settings.json not found)"

    key = "workbench.preferredDarkColorTheme" if profile["mode"] == "dark" else "workbench.preferredLightColorTheme"
    text = VSCODE_SETTINGS_FILE.read_text(encoding="utf-8")
    pattern = re.compile(rf'("{re.escape(key)}"\s*:\s*)"(?:\\.|[^"\\])*"')

    if pattern.search(text):
        updated = pattern.sub(lambda m: f'{m.group(1)}{json.dumps(theme_name)}', text, count=1)
    else:
        idx = text.rfind("}")
        if idx == -1:
            return "skipped (invalid settings.json)"
        prefix = text[:idx].rstrip()
        sep = "," if prefix and not prefix.endswith(("{", ",")) else ""
        updated = f'{prefix}{sep}\n    "{key}": {json.dumps(theme_name)}\n{text[idx:]}'

    VSCODE_SETTINGS_FILE.write_text(updated, encoding="utf-8")
    return f"{key} = {theme_name}"


def apply_macos_appearance(mode: str) -> bool:
    if sys.platform != "darwin":
        return False
    dark = "true" if mode == "dark" else "false"
    script = f'tell application "System Events" to tell appearance preferences to set dark mode to {dark}'
    res = subprocess.run(
        ["osascript", "-e", script],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        timeout=3,
    )
    return res.returncode == 0


def apply_macos_accent(accent: str) -> str | None:
    if sys.platform != "darwin":
        return None
    mapping = MACOS_ACCENTS.get(accent)
    if not mapping:
        return None

    accent_id, highlight = mapping
    subprocess.run(
        ["defaults", "write", "-g", "AppleAccentColor", "-int", str(accent_id)],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    subprocess.run(
        ["defaults", "write", "-g", "AppleHighlightColor", "-string", highlight],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    notify = (
        'ObjC.import("Foundation");'
        '$.NSDistributedNotificationCenter.defaultCenter'
        '.postNotificationNameObject("AppleColorPreferencesChangedNotification", null);'
    )
    subprocess.run(
        ["osascript", "-l", "JavaScript", "-e", notify],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        timeout=3,
    )
    return accent


def pick_theme(current: str | None) -> str | None:
    if not shutil.which("fzf"):
        print("fzf is required for interactive selection. Pass a theme name as argument.", file=sys.stderr)
        return None

    lines = []
    for name, prof in THEMES.items():
        marker = "*" if name == current else " "
        lines.append(f"{name}\t{marker} {name:<18} [{prof['mode']}]")

    fzf_height = "100%" if os.environ.get("TMUX") else "45%"

    res = subprocess.run(
        [
            "fzf",
            "--delimiter=\t",
            "--with-nth=2..",
            "--reverse",
            f"--height={fzf_height}",
            "--prompt=theme> ",
        ],
        input="\n".join(lines),
        text=True,
        stdout=subprocess.PIPE,
    )
    if res.returncode != 0 or not res.stdout.strip():
        return None
    return res.stdout.strip().split("\t", 1)[0]


def main() -> int:
    parser = argparse.ArgumentParser(description="Unified theme switcher for Ghostty, Tmux, Neovim, and VSCode.")
    parser.add_argument("name", nargs="?", choices=list(THEMES.keys()), help="Theme profile name")
    parser.add_argument("--list", action="store_true", help="List available theme profiles")
    parser.add_argument("--current", action="store_true", help="Show active theme profile")
    parser.add_argument(
        "--sync-mode",
        choices=["dark", "light"],
        help="Apply the default theme for the given mode without toggling macOS appearance",
    )
    args = parser.parse_args()

    state = load_state()

    if args.list:
        for name, prof in THEMES.items():
            print(f"{name} ({prof['mode']})")
        return 0

    if args.current:
        print(state.get("current") or "unset")
        return 0

    if args.sync_mode:
        current_profile = THEMES.get(state.get("current"))
        if current_profile and current_profile["mode"] == args.sync_mode:
            return 0
        selected = DEFAULT_DARK_THEME if args.sync_mode == "dark" else DEFAULT_LIGHT_THEME
    else:
        selected = args.name or pick_theme(state.get("current"))
        if not selected:
            return 0

    profile = THEMES[selected]
    macos_mode = False if args.sync_mode else apply_macos_appearance(profile["mode"])
    ghostty_reloaded = apply_ghostty(profile, state)
    apply_tmux(profile["tmux_accent"])
    apply_nvim(profile["nvim"])
    vscode_status = apply_vscode(profile)
    macos_accent = apply_macos_accent(profile["tmux_accent"])

    state["current"] = selected
    save_state(state)

    reload_key = "Cmd+Shift+," if sys.platform == "darwin" else "Ctrl+Shift+,"
    ghostty_note = "reloaded" if ghostty_reloaded else f"press {reload_key} to reload"
    print(f"Theme: {selected} ({profile['mode']})")
    print(f"  ghostty: {profile['ghostty']} ({ghostty_note})")
    print(f"  tmux:    accent={profile['tmux_accent']}")
    print(f"  nvim:    {profile['nvim']}")
    print(f"  vscode:  {vscode_status}")
    if macos_mode or macos_accent:
        macos_parts = []
        if macos_mode:
            macos_parts.append(f"mode={profile['mode']}")
        if macos_accent:
            macos_parts.append(f"accent={macos_accent}")
        print(f"  macos:   {', '.join(macos_parts)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
