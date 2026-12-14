#!/bin/sh
# Downloads the image of llmbot-hub made for this machine, checks it, and
# loads it into Docker as llmbot-hub:<version>.
set -eu

# The version here is the one docker-compose.yml and docker-compose.no-caddy.yml start.
VERSION=1.0.0

case "$(uname -m)" in
	x86_64 | amd64) arch=amd64 ;;
	aarch64 | arm64) arch=arm64 ;;
	*)
		echo "There is no image for $(uname -m)." >&2
		exit 1
		;;
esac

file="llmbot-hub-$VERSION-linux-$arch.tar.gz"
url="https://github.com/LanetteRC/llmbot-hub-docker/releases/download/v$VERSION"

# The download is removed at the end, and when a step fails too.
trap 'rm -f "$file"' EXIT

curl -fL --progress-bar -o "$file" "$url/$file"
if ! curl -fsSL "$url/SHA256SUMS" | grep " $file\$" | sha256sum -c -; then
	echo "The download does not match SHA256SUMS. Run the script again." >&2
	exit 1
fi
docker load -i "$file"
