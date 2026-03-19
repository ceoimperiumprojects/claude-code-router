#!/usr/bin/env bash
# Claude Code Router — install script
# Copies server to ~/.claude-proxy/ and adds auto-start to .bashrc

set -e

PROXY_DIR="$HOME/.claude-proxy"
SCRIPT="server.mjs"

echo "Installing Claude Code Router..."

# Create directory
mkdir -p "$PROXY_DIR"

# Copy server
cp "$(dirname "$0")/$SCRIPT" "$PROXY_DIR/$SCRIPT"
echo "  Copied $SCRIPT → $PROXY_DIR/"

# Check for MINIMAX_API_KEY
if [ -z "$MINIMAX_API_KEY" ]; then
  echo ""
  echo "  MINIMAX_API_KEY not set. Add it to your .bashrc:"
  echo '  export MINIMAX_API_KEY="your-key-here"'
  echo ""
  read -rp "  Enter your MiniMax API key (or press Enter to skip): " key
  if [ -n "$key" ]; then
    echo "" >> ~/.bashrc
    echo "export MINIMAX_API_KEY=\"$key\"" >> ~/.bashrc
    echo "  Added MINIMAX_API_KEY to .bashrc"
  fi
fi

# Add auto-start block to .bashrc (if not already there)
if ! grep -q "claude-proxy/server" ~/.bashrc 2>/dev/null; then
  cat >> ~/.bashrc << 'BLOCK'

# Claude Code Router — model routing (haiku → MiniMax, rest → Anthropic)
if ! pgrep -f "claude-proxy/server" &>/dev/null; then
  node ~/.claude-proxy/server.mjs &>/dev/null &
  sleep 1
fi
if curl -s http://localhost:4000/health &>/dev/null; then
  export ANTHROPIC_BASE_URL="http://localhost:4000"
else
  unset ANTHROPIC_BASE_URL
fi
BLOCK
  echo "  Added auto-start block to .bashrc"
else
  echo "  Auto-start block already in .bashrc (skipped)"
fi

echo ""
echo "Done! Open a new terminal or run: source ~/.bashrc"
echo "Then start Claude Code — /model haiku will use MiniMax, others go to Anthropic."
