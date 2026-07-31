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
EOF
