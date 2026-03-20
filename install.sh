#!/usr/bin/env bash
# Claude Code Router — install script
# Sets up systemd user service for auto-start + restart on crash

set -e

PROXY_DIR="$HOME/.claude-proxy"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "Installing Claude Code Router..."
echo ""

# Create directory and copy server
mkdir -p "$PROXY_DIR"
cp "$SCRIPT_DIR/server.mjs" "$PROXY_DIR/server.mjs"
echo "  [1/4] Copied server.mjs → $PROXY_DIR/"

# Get MiniMax API key
if [ -z "$MINIMAX_API_KEY" ]; then
  echo ""
  echo "  MiniMax API key required (get one at https://platform.minimax.io)"
  read -rp "  Enter your MiniMax API key: " key
  if [ -z "$key" ]; then
    echo "  Error: API key is required."
    exit 1
  fi
  MINIMAX_API_KEY="$key"
fi

# Install systemd service
SYSTEMD_DIR="$HOME/.config/systemd/user"
mkdir -p "$SYSTEMD_DIR"
sed "s|Environment=MINIMAX_API_KEY=.*|Environment=MINIMAX_API_KEY=$MINIMAX_API_KEY|" \
  "$SCRIPT_DIR/claude-code-router.service" > "$SYSTEMD_DIR/claude-code-router.service"
echo "  [2/4] Installed systemd service"

# Enable and start
systemctl --user daemon-reload
systemctl --user enable claude-code-router --quiet
systemctl --user start claude-code-router
echo "  [3/4] Service started and enabled on login"

# Add ANTHROPIC_BASE_URL to .bashrc
if ! grep -q 'ANTHROPIC_BASE_URL.*localhost:4000' ~/.bashrc 2>/dev/null; then
  cat >> ~/.bashrc << 'BLOCK'

# Claude Code Router — managed by systemd (claude-code-router.service)
export ANTHROPIC_BASE_URL="http://localhost:4000"
BLOCK
  echo "  [4/4] Added ANTHROPIC_BASE_URL to .bashrc"
else
  echo "  [4/4] ANTHROPIC_BASE_URL already in .bashrc (skipped)"
fi

# Verify
echo ""
sleep 2
if curl -s http://localhost:4000/health | grep -q '"ok"'; then
  echo "  ✓ Router is running on http://localhost:4000"
  echo ""
  echo "  Open a new terminal and run: claude"
  echo "  /model haiku  → MiniMax M2.7"
  echo "  /model sonnet → Anthropic"
  echo "  /model opus   → Anthropic"
  echo ""
  echo "  Manage with:"
  echo "    systemctl --user status claude-code-router"
  echo "    systemctl --user restart claude-code-router"
  echo "    journalctl --user -u claude-code-router -f"
else
  echo "  ✗ Router failed to start. Check logs:"
  echo "    journalctl --user -u claude-code-router --no-pager"
  exit 1
fi
