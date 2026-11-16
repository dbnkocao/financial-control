#!/bin/sh
# Copies a passing `npm run demo` recording to docs/: the video to docs/demo/ and the
# tutorial images to docs/tutorial/. Everything is copied next to the recording first,
# so a failed copy leaves docs/ untouched; only the final moves change docs/.
set -eu
cd "$(dirname "$0")/.."

# Only the demo.spec recording. With retries, a failed attempt leaves its own folder: take the newest.
video=$(ls -t demo-videos/demo-*/video.webm | head -n 1)
staging=demo-videos/publish

rm -rf "$staging"
mkdir -p "$staging/tutorial" ../docs/demo ../docs/tutorial
cp "$video" "$staging/apresentacao.webm"
cp demo-videos/tutorial/*.png "$staging/tutorial/"

# Replaces the whole image set, so images no longer taken by demo.spec do not linger.
rm -f ../docs/tutorial/*.png
mv "$staging"/tutorial/*.png ../docs/tutorial/
mv "$staging/apresentacao.webm" ../docs/demo/apresentacao.webm
rm -rf "$staging"
