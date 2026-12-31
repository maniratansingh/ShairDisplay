# Packaging, releases, apt repository & updates

Everything needed to build, test and publish **ShairDisplay All-in-One** as a
single installable package.

| Component | Source | Author | License |
| :--- | :--- | :--- | :--- |
| ShairDisplay UI | this repository | Mani Ratan Singh | MIT |
| Shairport Sync 5.9 | `vendor/shairport-sync/` | Mike Brady — https://github.com/mikebrady/shairport-sync | MIT-style core + third-party (see `LICENSES/`) |
| NQPTP 1.2.9 | `vendor/nqptp/` | Mike Brady — https://github.com/mikebrady/nqptp | GPL-2.0 |

See [`../CREDITS.md`](../CREDITS.md) and [`../docs/ARCHITECTURE.md`](../docs/ARCHITECTURE.md).

## What the deployables are

| Deployable | Built by | Output |
| :--- | :--- | :--- |
| One-shot source installer | `./install-all-in-one.sh` | builds + installs NQPTP, Shairport Sync, UI, services, runs preflight |
| Single `.deb` package | `packaging/deb/build-deb.sh` | `dist/shairdisplay-all-in-one_<ver>_<arch>.deb` |
| apt repository | `packaging/apt/build-apt-repo.sh` | `dist/apt-repo/` (static repo, unsigned, `trusted=yes`) |
| Source tarball | `./package-all-in-one.sh` | `dist/shairdisplay-all-in-one-<version>.tar.gz` |

## Building the `.deb`

Run **on the target architecture** (on the Raspberry Pi, arm64, Debian 13 /
Raspberry Pi OS trixie):

```bash
./packaging/deb/build-deb.sh
sudo apt install ./dist/shairdisplay-all-in-one_*.deb
shairdisplay-preflight
```

- Version scheme: `<VERSION>+shairport<tag>+nqptp<tag>-<revision>` (e.g.
  `1.0.0+shairport5.9.1.ga3d52b80+nqptp1.2.9-1`). `VERSION` holds the
  ShairDisplay version, `packaging/deb/revision` is incremented for every
  published build so `apt upgrade` picks it up.
- The `.deb` builds NQPTP + Shairport Sync from `vendor/`, adds the UI with its
  production `node_modules`, units, docs, licenses, vendored sources and the
  maintainer scripts (`postinst`, `prerm`, `postrm`).
- `postinst` creates the `shairport-sync` system user, installs the reference
  `/etc/shairport-sync.conf` **only if none exists**, picks the first regular
  desktop user (uid ≥ 1000) for `airplay-dashboard.service` via a systemd
  drop-in, configures kiosk autostart for that user, then enables/starts
  `nqptp`, `shairport-sync` and `airplay-dashboard`.
- `/etc/shairport-sync.conf` and the user's autostart entries are never
  overwritten and are left in place on remove/purge.

## Building & publishing the apt repository

The static repo is served by GitHub Pages from the `gh-pages` branch under
`apt/`:

```
https://maniratansingh.github.io/ShairDisplay/apt
  dists/stable/Release
  dists/stable/main/binary-arm64/Packages(.gz)
  pool/main/s/shairdisplay-all-in-one/*.deb
```

On an arm64 Debian 13 build host (the Pi):

```bash
# check upstream + bump revision + build .deb + rebuild dist/apt-repo
./packaging/apt/publish-apt-repo.sh --update-upstream

# push dist/apt-repo to gh-pages:/apt (needs GitHub credentials or GITHUB_TOKEN)
./packaging/apt/push-apt-repo.sh
```

(or run `publish-apt-repo.sh --update-upstream --push` in one go). The push
step can also be run from any machine that has the repository contents and
GitHub access.

On users' Raspberry Pis:

```bash
echo "deb [trusted=yes] https://maniratansingh.github.io/ShairDisplay/apt stable main" \
  | sudo tee /etc/apt/sources.list.d/shairdisplay.list
sudo apt update
sudo apt install shairdisplay-all-in-one     # first install
sudo apt update && sudo apt upgrade          # every future update
```

> The repository is not GPG-signed, hence `[trusted=yes]`. GPG signing
> (`signed-by=`) can be added later without changing the layout.

## How updates work (upstream + UI)

`packaging/update-upstream.sh` compares `vendor/upstream.env` with the latest
`master` of `mikebrady/shairport-sync` and `mikebrady/nqptp`:

- **Upstream unchanged** → `vendor/` is untouched, exit 0 → only the ShairDisplay
  UI / packaging is rebuilt and released ("UI-only update").
- **Upstream changed** → each changed repository is re-cloned, its `vendor/`
  snapshot is replaced, the local patches in `patches/<project>/` are re-applied
  and `vendor/upstream.env` is updated → the new package carries the upstream
  update together with the UI.
- **Local patch conflicts** → the affected snapshot is rolled back to the pinned
  version and the script exits 3, so a human can rebase the patch before
  publishing (nothing is broken or half-updated).

### Automatic publishing with GitHub Actions

`.github/workflows/all-in-one-publish.yml` runs on:

- every push to `all-in-one` (except bot commits marked `[skip ci]`),
- a weekly schedule (Mondays 03:00 UTC) to catch upstream releases,
- manual `workflow_dispatch`.

The job runs in a `debian:trixie` container on an arm64 runner, refreshes
upstream if needed, bumps the revision, builds the `.deb` and the apt repo and
pushes `apt/` to `gh-pages`. If a local patch needs manual rebasing the job
fails loudly instead of publishing a broken package.

> Note: the workflow is provided ready-to-use but has not been executed on
> GitHub Actions during the initial packaging session (the first packages were
> built and tested locally on the reference Raspberry Pi 4).

## Manual release checklist

```bash
./tests/run-tests.sh                     # unit/syntax + preflight checks
./packaging/apt/publish-apt-repo.sh --update-upstream --push
git add -A vendor packaging/deb/revision && git commit -m "release: ..."
git push origin all-in-one
```
