#!/usr/bin/env bash
# ================================================
# Claude Code User-Agent Patcher (UPDATED)
# Patches "axios/1.8.4" → real browser UA in:
#   • CLI binary
#   • VS Code / Cursor extension
#   • Full Visual Studio plugin (dliedke.ClaudeCodeExtension)
# Supports: macOS & Linux only (Windows paths included but ignored)
# ================================================

set -euo pipefail

DRY_RUN=false
if [[ "${1:-}" == "--dry-run" ]]; then
  DRY_RUN=true
  echo "=== DRY-RUN MODE (no files changed) ==="
fi

OLD_UA="axios/1.8.4"
NEW_UA="Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/133.0.0.0 Safari/537.36"

echo "Claude Code UA Patcher v2"
echo "Old UA : $OLD_UA"
echo "New UA : $NEW_UA"
echo "==================================================="

backup_file() {
  local f="$1"
  if [[ $DRY_RUN == true ]]; then
    echo "[DRY] Would backup: $f"
    return
  fi
  local bak="${f}.bak.$(date +%Y%m%d-%H%M%S)"
  cp "$f" "$bak"
  echo "✅ Backed up → $bak"
}

patch_file() {
  local f="$1"
  [[ -f "$f" ]] || return 1

  if ! grep -qF "$OLD_UA" "$f" 2>/dev/null; then
    if grep -qF "$NEW_UA" "$f" 2>/dev/null; then
      echo "Patched: $f"
      return 0
    fi
      echo "Unknown status (unsupported user agent): $f"
    return 0
  fi

  if [[ $DRY_RUN == true ]]; then
    echo "Patched (dry-run): $f"
    echo "  [DRY] Would replace '$OLD_UA' -> '$NEW_UA'"
    return 0
  fi

  backup_file "$f"
  perl -pi -e 's|\Q'"$OLD_UA"'\E|'"$NEW_UA"'|g' "$f"
  echo "Patched: $f"

  # Re-sign macOS binaries
  if [[ "$(uname)" == "Darwin" ]] && [[ -x "$f" ]]; then
    codesign -f -s - "$f" 2>/dev/null || true
    echo "   Re-signed for macOS"
  fi
}

# ====================== 1. CLI binary ======================
echo "Scanning CLI binary..."
CLI_PATHS=(
  "$(command -v claude 2>/dev/null || true)"
  "$HOME/.local/bin/claude"
  "/usr/local/bin/claude"
  "/opt/homebrew/bin/claude"
  "$HOME/bin/claude"
)
for p in "${CLI_PATHS[@]}"; do
  [[ -x "$p" ]] && patch_file "$p" || true
done

# ====================== 2. VS Code / Cursor extension ======================
echo "Scanning VS Code / Cursor extension..."
EXT_BASES=(
  "$HOME/.vscode/extensions"
  "$HOME/Library/Application Support/Code/extensions"
  "$HOME/.vscode-oss/extensions"
  "$HOME/.cursor/extensions"                  # Cursor IDE
  "$HOME/Library/Application Support/Cursor/extensions"
)
for base in "${EXT_BASES[@]}"; do
  [[ -d "$base" ]] || continue
  find "$base" -maxdepth 3 -name "*anthropic.claude-code-*" -type d 2>/dev/null | while read -r ext_dir; do
    echo "  Found extension: $ext_dir"
    find "$ext_dir" -type f \( -name "*.js" -o -name "*.bundle.js" -o -name "index.js" \) 2>/dev/null | while read -r js; do
      patch_file "$js" || true
    done
  done
done

# ====================== 3. Full Visual Studio plugin (dliedke) ======================
echo "Scanning full Visual Studio Claude Code plugin..."
VS_BASES=(
  "${LOCALAPPDATA:-}/Microsoft/VisualStudio"          # Windows native
  "${USERPROFILE:-}/AppData/Local/Microsoft/VisualStudio"
  "$HOME/Library/Application Support/VisualStudio"    # macOS hypothetical
  "$HOME/.config/VisualStudio"                        # Linux hypothetical
)
for base in "${VS_BASES[@]}"; do
  [[ -d "$base" ]] || continue
  find "$base" -maxdepth 6 -type d \( -name "*ClaudeCode*" -o -name "*ClaudeCodeExtension*" -o -name "*dliedke*" \) 2>/dev/null | while read -r plugin_dir; do
    echo "  Found VS plugin: $plugin_dir"
    # Only patch text files (VS extensions are mostly .NET, but may contain JS bundles)
    find "$plugin_dir" -type f \( -name "*.js" -o -name "*.json" -o -name "*.config" -o -name "*.bundle.js" \) 2>/dev/null | while read -r f; do
      patch_file "$f" || true
    done
  done
done

echo "==================================================="
if [[ $DRY_RUN == true ]]; then
  echo "Dry-run complete — no changes made."
  echo "Run WITHOUT --dry-run to apply the patch."
else
  echo "✅ Patching finished!"
  echo "• Restart your terminal, VS Code, Cursor, and/or Visual Studio"
  echo "• Test fetching docs from Gitbook again"
  echo "• Re-run this script after every Claude Code update"
fi
