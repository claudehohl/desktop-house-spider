#!/usr/bin/env bash
# Installs Godot and the given export templates: install-godot.sh <template file>...
set -euo pipefail

base="https://github.com/godotengine/godot/releases/download/$GODOT_VERSION-stable"
engine="Godot_v$GODOT_VERSION-stable_linux.x86_64"
templates="Godot_v$GODOT_VERSION-stable_export_templates.tpz"
target="$HOME/.local/share/godot/export_templates/$GODOT_VERSION.stable"

mkdir -p "$RUNNER_TEMP/godot" "$HOME/.local/bin" "$target"
cd "$RUNNER_TEMP/godot"
curl -fsSL --retry 3 --parallel --remote-name-all \
  "$base/$engine.zip" "$base/$templates" "$base/SHA512-SUMS.txt"
grep -E "  ($engine\.zip|$templates)$" SHA512-SUMS.txt > wanted.txt
test "$(wc -l < wanted.txt)" -eq 2
sha512sum --check wanted.txt

unzip -q "$engine.zip"
mv "$engine" "$HOME/.local/bin/godot"
echo "$HOME/.local/bin" >> "$GITHUB_PATH"
unzip -q -j "$templates" templates/version.txt "${@/#/templates/}" -d "$target"
