#!/usr/bin/env bash
# System-level prerequisites for building/running this TSWoW fork on Ubuntu.
# Run as root (sudo bash setup-ubuntu.sh). See SETUP.md for the full flow,
# including the separate OpenSSL 1.1.1 build and Node 14 install.
set -euo pipefail

apt-get update

apt-get install -y curl git build-essential

apt-get install -y \
    clang cmake make gcc g++ \
    libmariadb-dev libssl-dev libbz2-dev libreadline-dev libncurses-dev \
    libboost-all-dev mariadb-server p7zip-full gdb

# On low-RAM boxes, linking TrinityCore's larger targets (e.g. libgame.so)
# with several parallel jobs can OOM without swap as a safety net. Skips
# cleanly if swap already exists (e.g. re-running this script, or the VPS
# provider already set one up). Size is overridable: SWAP_SIZE=8G bash setup-ubuntu.sh
SWAP_SIZE="${SWAP_SIZE:-4G}"
if [ "$(swapon --show | wc -l)" -eq 0 ] && [ ! -f /swapfile ]; then
    fallocate -l "$SWAP_SIZE" /swapfile
    chmod 600 /swapfile
    mkswap /swapfile
    swapon /swapfile
    grep -q '^/swapfile ' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
    echo "Created ${SWAP_SIZE} swapfile at /swapfile"
else
    echo "Swap already present, skipping swapfile creation."
fi

# Ubuntu only ships mariadb_config; TrinityCore's CMake looks for mysql_config.
if [ ! -e /usr/bin/mysql_config ]; then
    ln -s /usr/bin/mariadb_config /usr/bin/mysql_config
fi

systemctl enable --now mariadb

mysql -u root <<'SQL'
CREATE USER IF NOT EXISTS 'tswow'@'localhost' IDENTIFIED BY 'password';
GRANT ALL PRIVILEGES ON *.* TO 'tswow'@'localhost';
FLUSH PRIVILEGES;
SQL

cat <<'EOF'

System prerequisites installed.

Next, as your normal user (NOT root):

  1. Install Node 14 via nvm (TSWoW's native addons need this exact ABI):
       curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.7/install.sh | bash
       source ~/.bashrc
       nvm install 14
       nvm use 14

  2. Build OpenSSL 1.1.1 (this TrinityCore fork needs 1.0/1.1, Ubuntu ships 3.0):
       bash build-openssl-1.1.sh

  Then continue with SETUP.md section 3 onward.

  On a small box (e.g. 2 vCPU / 4GB RAM), lower the build's parallelism to
  avoid the linker getting OOM-killed:
       export TSWOW_MAKE_JOBS=2
  before running build.js (section 4). Slower, but safe. The swapfile set up
  above is a backstop, not a substitute for this on very small machines.
EOF
