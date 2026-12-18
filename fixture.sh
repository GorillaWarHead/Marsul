#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p ../Test
ditto Marsul.app ../Test/InboxCheck.app
plutil -replace CFBundleIdentifier -string com.geniescale.marsul.fixture ../Test/InboxCheck.app/Contents/Info.plist
codesign -fs - ../Test/InboxCheck.app
