#!/bin/bash
# build.sh — build MacTonerMenuBar from source and install to /Applications.
# Needs the Xcode command line tools (xcode-select --install).
# Most people should use the release one-liner in the README instead.
set -euo pipefail
cd "$(dirname "$0")"
./bundle.sh
ditto -c -k --keepParent dist/MacTonerMenuBar.app dist/MacTonerMenuBar.zip
shasum -a 256 dist/MacTonerMenuBar.zip > dist/MacTonerMenuBar.zip.sha256
./install.sh --zip dist/MacTonerMenuBar.zip --sha256 dist/MacTonerMenuBar.zip.sha256
