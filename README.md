# Dotfiles

Personal configurations for macOS and Linux, managed via a lightweight symlink script (`setup.sh`) and a `Brewfile`.

## Layout

`setup.sh` uses a hybrid symlinking approach:

1. **Granular `~/.config` symlinks** (`aerospace`, `fish`, `ghostty`, `git`, `tmux`, `typewhisper`, `yazi`, `zed`): Symlinks only tracked files (ignoring `.DS_Store`), leaving local caches, history, and completions untouched. Skips macOS-only apps (`aerospace`, `typewhisper`) on Linux and generates `ghostty/local.conf` with the local `fish` path.
2. **Directory symlink** (`nvim/`): Symlinks the entire Neovim config directory to `~/.config/nvim`.
3. **Custom targets**:
   - `agents/AGENTS.md` → `~/.gemini/AGENTS.md`, `~/.claude/CLAUDE.md`
   - `lazygit/`, `sioyek/` → platform-specific config directories (`~/Library/Application Support/` on macOS)
   - `rclone_sync/` → `~/.rcloneignore`, `~/bin/gdrive-backup.sh`, macOS LaunchAgent
   - `theme/theme.py` → `~/bin/theme` (unified Ghostty, Tmux, Neovim, VSCode, and macOS accent theme switcher; `prefix + T` in tmux)

## Usage

```sh
git clone https://github.com/yezdata/dotfiles.git ~/dotfiles
cd ~/dotfiles
./setup.sh
```

Optionally install Homebrew packages on macOS:

```sh
brew bundle --file=Brewfile
```
