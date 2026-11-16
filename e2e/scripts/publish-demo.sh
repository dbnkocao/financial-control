#!/bin/sh
# Copies a passing `npm run demo` recording to docs/. Everything is staged next to
# the recording first, then moved into place, so a failed copy leaves docs/ untouched.
set -eu
cd "$(dirname "$0")/.."

# With retries, a failed attempt leaves its own folder: take the newest video.
video=$(ls -t demo-videos/*/video.webm | head -n 1)
staging=demo-videos/publish

rm -rf "$staging"
mkdir -p "$staging/tutorial" ../docs/demo ../docs/tutorial
cp "$video" "$staging/apresentacao.webm"
cp demo-videos/tutorial/*.png "$staging/tutorial/"

mv "$staging/apresentacao.webm" ../docs/demo/apresentacao.webm
mv "$staging"/tutorial/*.png ../docs/tutorial/
rm -rf "$staging"
