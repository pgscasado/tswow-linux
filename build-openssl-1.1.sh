#!/usr/bin/env bash
# Builds OpenSSL 1.1.1 into $HOME/openssl-1.1.1, for use as OPENSSL_ROOT_DIR
# when building this TrinityCore fork (which requires OpenSSL 1.0/1.1; modern
# Ubuntu ships 3.0). Does not touch the system OpenSSL.
set -euo pipefail

VERSION=1.1.1w
PREFIX="$HOME/openssl-1.1.1"
WORKDIR=$(mktemp -d)

trap 'rm -rf "$WORKDIR"' EXIT

if [ -f "$PREFIX/lib/libssl.so.1.1" ]; then
    echo "OpenSSL 1.1.1 already built at $PREFIX, skipping."
    exit 0
fi

cd "$WORKDIR"
curl -fsSLO "https://www.openssl.org/source/openssl-${VERSION}.tar.gz"
tar xzf "openssl-${VERSION}.tar.gz"
cd "openssl-${VERSION}"

./config --prefix="$PREFIX" --openssldir="$PREFIX/ssl" shared
make -j"$(nproc)"
make install_sw

echo "OpenSSL $VERSION installed to $PREFIX"
echo "Export before building: export OPENSSL_ROOT_DIR=$PREFIX"
