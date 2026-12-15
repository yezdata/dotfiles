#!/bin/bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Theme Picker
# @raycast.mode silent

# Optional parameters:
# @raycast.packageName Dotfiles
# @raycast.argument1 { "type": "dropdown", "placeholder": "Theme", "data": [{"title": "vscode (dark)", "value": "vscode"}, {"title": "vscode-light (light)", "value": "vscode-light"}, {"title": "ashen (dark)", "value": "ashen"}, {"title": "tokyonight-night (dark)", "value": "tokyonight-night"}, {"title": "tokyonight-storm (dark)", "value": "tokyonight-storm"}, {"title": "tokyonight-moon (dark)", "value": "tokyonight-moon"}, {"title": "monoglow-z (dark)", "value": "monoglow-z"}, {"title": "monoglow-lack (dark)", "value": "monoglow-lack"}, {"title": "monoglow-void (dark)", "value": "monoglow-void"}, {"title": "monoglow-light (light)", "value": "monoglow-light"}, {"title": "vesper (dark)", "value": "vesper"}, {"title": "github-dark (dark)", "value": "github-dark"}, {"title": "github-light (light)", "value": "github-light"}] }

set -e

export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

"$HOME/bin/theme" "$1" >/dev/null
echo "Theme: $1"
