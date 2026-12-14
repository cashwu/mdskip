#!/bin/sh
# Builds mdskip from source and installs it.
#
#   curl -fsSL https://raw.githubusercontent.com/cashwu/mdskip/main/install.sh | sh
#
# Set INSTALL_DIR to choose where the binary goes (default: ~/.local/bin).
set -eu

REPO="https://github.com/cashwu/mdskip.git"
INSTALL_DIR="${INSTALL_DIR:-$HOME/.local/bin}"

if [ "$(uname -s)" != "Darwin" ]; then
    echo "mdskip only runs on macOS." >&2
    exit 1
fi
if ! xcrun --find swift >/dev/null 2>&1; then
    echo "Swift is required. Install the Command Line Tools with: xcode-select --install" >&2
    exit 1
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

echo "Downloading mdskip..."
git clone --quiet --depth 1 "$REPO" "$work/mdskip"

echo "Building (this takes about a minute)..."
(cd "$work/mdskip" && xcrun swift build -c release --disable-sandbox >/dev/null)

mkdir -p "$INSTALL_DIR"
install -m 755 "$work/mdskip/.build/release/mdskip" "$INSTALL_DIR/mdskip"
echo "Installed $INSTALL_DIR/mdskip"

case ":$PATH:" in
    *":$INSTALL_DIR:"*) ;;
    *) echo "Add $INSTALL_DIR to your PATH to run mdskip from anywhere." ;;
esac
