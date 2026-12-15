#!/bin/sh

set -e

DOTFILES_DIR="$(cd "$(dirname "$0")" && pwd)"
TARGET_CONFIG_DIR="$HOME/.config"
TARGET_BIN_DIR="$HOME/bin"

mkdir -p "$TARGET_CONFIG_DIR" "$TARGET_BIN_DIR"


# 1: File link
for app in aerospace fish ghostty git tmux typewhisper yazi zed; do
    if [ "$(uname -s)" != "Darwin" ] && { [ "$app" = "aerospace" ] || [ "$app" = "typewhisper" ]; }; then
        continue
    fi

    if [ -d "$DOTFILES_DIR/$app" ]; then
        echo "Synchronizing $app"
        
        find "$DOTFILES_DIR/$app" -type f ! -name ".DS_Store" | while read -r src_file; do
            
            rel_path="${src_file#$DOTFILES_DIR/}"
            dst_file="$TARGET_CONFIG_DIR/$rel_path"

            mkdir -p "$(dirname "$dst_file")"

            if [ -e "$dst_file" ] || [ -L "$dst_file" ]; then
                rm -f "$dst_file"
            fi

            ln -s "$src_file" "$dst_file"
            echo "  [OK] $rel_path"
        done

        if [ "$app" = "ghostty" ]; then
            fish_bin="$(command -v fish 2>/dev/null || true)"
            if [ -z "$fish_bin" ] && [ -x "/opt/homebrew/bin/fish" ]; then
                fish_bin="/opt/homebrew/bin/fish"
            fi
            if [ -n "$fish_bin" ]; then
                printf 'command = %s\n' "$fish_bin" > "$TARGET_CONFIG_DIR/ghostty/local.conf"
                echo "  [OK] ghostty/local.conf (command = $fish_bin)"
            fi
        fi
    fi
done


# 2: Dir link
if [ -d "$DOTFILES_DIR/nvim" ]; then
    echo "Synchronizing nvim/"
    dst_nvim="$TARGET_CONFIG_DIR/nvim"

    if [ -e "$dst_nvim" ] || [ -L "$dst_nvim" ]; then
        rm -rf "$dst_nvim"
    fi

    ln -s "$DOTFILES_DIR/nvim" "$dst_nvim"
    echo "  [OK] nvim/"
fi

if [ -d "$DOTFILES_DIR/karabiner" ] && [ "$(uname -s)" = "Darwin" ]; then
    echo "Synchronizing karabiner/"
    dst_karabiner="$TARGET_CONFIG_DIR/karabiner"

    if [ -e "$dst_karabiner" ] || [ -L "$dst_karabiner" ]; then
        rm -rf "$dst_karabiner"
    fi

    ln -s "$DOTFILES_DIR/karabiner" "$dst_karabiner"
    echo "  [OK] karabiner/"
fi


# 3. Shared agent instructions (Gemini, Claude)
src_agents="$DOTFILES_DIR/agents/AGENTS.md"

if [ -f "$src_agents" ]; then
    echo "Synchronizing agent instructions"

    for target in "$HOME/.gemini:AGENTS.md" "$HOME/.claude:CLAUDE.md"; do
        dst_dir="${target%%:*}"
        dst_name="${target##*:}"

        if [ ! -d "$dst_dir" ]; then
            continue
        fi

        dst_agents="$dst_dir/$dst_name"

        if [ -e "$dst_agents" ] || [ -L "$dst_agents" ]; then
            rm -f "$dst_agents"
        fi

        ln -s "$src_agents" "$dst_agents"
        echo "  [OK] ${dst_dir#$HOME/}/$dst_name"
    done
fi


# 4: Rclone & Backup Scripts (macOS only)
RCLONE_DIR="$DOTFILES_DIR/rclone_sync"

if [ -d "$RCLONE_DIR" ] && [ "$(uname -s)" = "Darwin" ]; then
    echo "Synchronizing rclone_sync/"

    # .rcloneignore -> ~/.rcloneignore
    src_ignore="$RCLONE_DIR/.rcloneignore"
    dst_ignore="$HOME/.rcloneignore"

    if [ -f "$src_ignore" ]; then
        if [ -e "$dst_ignore" ] || [ -L "$dst_ignore" ]; then
            rm -f "$dst_ignore"
        fi

        ln -s "$src_ignore" "$dst_ignore"
        echo "  [OK] .rcloneignore"
    fi

    # gdrive-backup.sh -> ~/bin/gdrive-backup.sh
    src_backup="$RCLONE_DIR/gdrive-backup.sh"
    dst_backup="$TARGET_BIN_DIR/gdrive-backup.sh"

    if [ -f "$src_backup" ]; then
        chmod +x "$src_backup"

        if [ -e "$dst_backup" ] || [ -L "$dst_backup" ]; then
            rm -f "$dst_backup"
        fi

        ln -s "$src_backup" "$dst_backup"
        echo "  [OK] bin/gdrive-backup.sh"
    fi

    src_plist="$RCLONE_DIR/com.jezva.gdrivebackup.plist"
    dst_plist_dir="$HOME/Library/LaunchAgents"
    dst_plist="$dst_plist_dir/com.jezva.gdrivebackup.plist"

    if [ -f "$src_plist" ] && [ "$(uname -s)" = "Darwin" ]; then
        mkdir -p "$dst_plist_dir"

        if [ -e "$dst_plist" ] || [ -L "$dst_plist" ]; then
            rm -f "$dst_plist"
        fi

        ln -s "$src_plist" "$dst_plist"
        echo "  [OK] Library/LaunchAgents/com.jezva.gdrivebackup.plist"

        if ! launchctl print "gui/$(id -u)/com.jezva.gdrivebackup" >/dev/null 2>&1; then
            echo "  [INFO] LaunchAgent is not loaded. Load manually: launchctl bootstrap gui/$(id -u) $dst_plist"
        fi
    fi

fi


# 5: Sioyek
if [ "$(uname -s)" = "Darwin" ]; then
    SIOYEK_DST="$HOME/Library/Application Support/sioyek"
else
    SIOYEK_DST="$HOME/.local/share/sioyek"
fi

if [ -d "$DOTFILES_DIR/sioyek" ]; then
    echo "Synchronizing sioyek/"
    mkdir -p "$SIOYEK_DST"

    for src_file in "$DOTFILES_DIR"/sioyek/*.config; do
        dst_file="$SIOYEK_DST/$(basename "$src_file")"

        if [ -e "$dst_file" ] || [ -L "$dst_file" ]; then
            rm -f "$dst_file"
        fi

        ln -s "$src_file" "$dst_file"
        echo "  [OK] sioyek/$(basename "$src_file")"
    done
fi


# 6: Lazygit
if [ "$(uname -s)" = "Darwin" ]; then
    LAZYGIT_DST="$HOME/Library/Application Support/lazygit"
else
    LAZYGIT_DST="$TARGET_CONFIG_DIR/lazygit"
fi

if [ -f "$DOTFILES_DIR/lazygit/config.yml" ]; then
    echo "Synchronizing lazygit/"
    mkdir -p "$LAZYGIT_DST"
    dst_file="$LAZYGIT_DST/config.yml"

    if [ -e "$dst_file" ] || [ -L "$dst_file" ]; then
        rm -f "$dst_file"
    fi

    ln -s "$DOTFILES_DIR/lazygit/config.yml" "$dst_file"
    echo "  [OK] lazygit/config.yml"
fi


# 7: Theme Switcher
src_theme="$DOTFILES_DIR/theme/theme.py"
dst_theme="$TARGET_BIN_DIR/theme"

if [ -f "$src_theme" ]; then
    echo "Synchronizing theme/"
    chmod +x "$src_theme"

    if [ -e "$dst_theme" ] || [ -L "$dst_theme" ]; then
        rm -f "$dst_theme"
    fi

    ln -s "$src_theme" "$dst_theme"
    echo "  [OK] bin/theme"
fi


# 8: Hammerspoon (macOS only)
if [ -d "$DOTFILES_DIR/hammerspoon" ] && [ "$(uname -s)" = "Darwin" ]; then
    echo "Synchronizing hammerspoon/"
    dst_hs="$HOME/.hammerspoon"

    if [ -e "$dst_hs" ] || [ -L "$dst_hs" ]; then
        rm -rf "$dst_hs"
    fi

    ln -s "$DOTFILES_DIR/hammerspoon" "$dst_hs"
    echo "  [OK] .hammerspoon/"
fi
