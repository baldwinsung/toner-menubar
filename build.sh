#!/bin/bash
# build.sh — build TonerMenuBar from source and install to /Applications.
# Needs the Xcode command line tools (xcode-select --install).
# Most people should use the release one-liner in the README instead.
set -euo pipefail
cd "$(dirname "$0")"
./bundle.sh
ditto -c -k --keepParent dist/TonerMenuBar.app dist/TonerMenuBar.zip
shasum -a 256 dist/TonerMenuBar.zip > dist/TonerMenuBar.zip.sha256
./install.sh --zip dist/TonerMenuBar.zip --sha256 dist/TonerMenuBar.zip.sha256
