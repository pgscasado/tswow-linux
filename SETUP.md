# Running TSWoW on Ubuntu

This is TSWoW's own build/runtime source (`tswow-scripts`, `tswow-core`),
patched to actually build and run on Ubuntu, pinned via the `cores/TrinityCore`
submodule to the exact commit used by the reference Windows install so that
custom content (datascripts/livescripts) compiles unmodified.

Your game content (the `zero-core` module, `default` dataset, etc.) lives in a
**separate** repo — this one is only the engine/build tooling.

## 1. System prerequisites

```
sudo bash setup-ubuntu.sh
```

This installs the apt packages TrinityCore/TSWoW need, starts MariaDB, creates
a `tswow`/`password` MySQL user, and symlinks `mariadb_config` as `mysql_config`
(Ubuntu 24.04 only ships the former; TrinityCore's CMake looks for the latter).

Then, as your normal user (not root), install Node 14 via nvm — TSWoW's native
addons (`deasync`, etc.) are only ABI-compatible with this exact version:

```
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.7/install.sh | bash
source ~/.bashrc
nvm install 14
nvm use 14
```

## 2. Build OpenSSL 1.1.1

This TrinityCore fork requires OpenSSL 1.0/1.1; Ubuntu 24.04 ships 3.0. Build a
local copy (doesn't touch the system OpenSSL used by everything else):

```
bash build-openssl-1.1.sh
```

Installs to `~/openssl-1.1.1`. The build script picks this up via
`OPENSSL_ROOT_DIR`.

## 3. Clone and configure

```
git clone --recurse-submodules <this-repo-url> tswow-source
cd tswow-source
cp build.default.conf build.conf
```

Edit `build.conf` — `BuildDirectory`/`InstallDirectory` default to `./build`
and `./install` (relative to this checkout), which is fine unless you want
them elsewhere.

```
nvm use 14
npm i
```

## 4. Build

```
export OPENSSL_ROOT_DIR=$HOME/openssl-1.1.1
node -r source-map-support/register build.js
```

This compiles TrinityCore (authserver/worldserver/scripts) and TSWoW's own
runtime, and drops everything under `install/`. Expect ~30-40 minutes for a
clean TrinityCore compile on a reasonably-specced machine (4+ cores, 8+GB RAM).

On a small box (e.g. 2 vCPU / 4GB RAM), set `TSWOW_MAKE_JOBS` to something
low before running the build — otherwise the linker can get OOM-killed partway
through linking TrinityCore's larger targets (`libgame.so` in particular):

```
export TSWOW_MAKE_JOBS=2
```

`setup-ubuntu.sh` also creates a swapfile as a backstop, but on very small
machines that's not a substitute for lowering parallelism — expect a slower,
several-hour build instead of ~30-40 minutes.

**First run only:** it will pause asking for a TDB world-database dump at a
path like `build/TDB_full_world_335.<version>.sql`. Download the matching
version from https://github.com/TrinityCore/TrinityCore/releases (search
"TDB" tags), extract the `.7z`, and place the `.sql` at the requested path,
then re-run the same build command — it picks up where it left off.

## 5. Bring in your content

Copy (or `git clone`) your content repo's module(s) into `install/modules/`,
e.g.:

```
rsync -a --exclude=build --exclude=node_modules --exclude=.git \
  /path/to/your-content-repo/zero-core/ install/modules/zero-core/
rsync -a /path/to/your-content-repo/default/ install/modules/default/
```

Edit `install/node.conf`:
- `Default.Realm` / `AutoStart.Realms` → your realm's name (e.g. `"zero-core.realm"`)
- `Default.Client` → path to a copy of the WoW client's data (only needed for
  the one-time `build data` step below, not for running the server day-to-day
  — pass `server-mode` on the CLI to skip the client-existence check if you
  don't have one on this box)
- `Database.*` → should already read `tswow`/`password`/`localhost:3306`,
  matching the MySQL user `setup-ubuntu.sh` created

## 6. Build datascripts into the database

The compiled Lua/livescripts reference concrete item/creature/spell IDs that
only exist once your TypeScript datascripts have actually run and written to
the database — skip this and `worldserver` will crash on startup with a
null-pointer dereference the first time a script references a missing ID.

Temporarily set `AutoStart.Realms = []` in `node.conf` (so `worldserver`
doesn't try to start before the data exists), then:

```
cd install
nvm use 14
node -r source-map-support/register bin/scripts/runtime/runtime/TSWoW.js
```

Once it reaches the `TC>`-style interactive prompt (actually the general
command prompt, printed as terminal-kit's `>`), type:

```
build data
```

Wait for `Finished building DataScripts for dataset dataset`, then Ctrl+C,
restore `AutoStart.Realms` in `node.conf`, and start it again for real.

## 7. Run

```
cd install
nvm use
npm start   # or: npm run stop  to kill any running instance first
```

`authserver` listens on **3724**, `worldserver` on **8085** (both `0.0.0.0` —
put a firewall in front of everything except those two ports; keep MySQL's
3306 off the public interface).

Create your first account from the running console:

```
account create <username> <password>
account set gmlevel <username> 3 -1
```

## Notes on the fixes in this fork

See the `linux-port` commit(s) for details, but in short: several of TSWoW's
own build/runtime scripts assumed a global `tsc`/`tstl`/`swc` install and a
Windows-shaped install layout; those are fixed here. `vendor/sol2` is a
patched copy of the Lua binding library TrinityCore vendors — upstream sol2
at the pinned commit doesn't compile under Clang (a template/`noexcept`
overload-resolution ambiguity); this is wired in via
`FETCHCONTENT_SOURCE_DIR_SOL2` so CMake never touches the network for it.
The `cores/TrinityCore` submodule itself is **unmodified** upstream code,
pinned at the exact commit the reference Windows install uses.
