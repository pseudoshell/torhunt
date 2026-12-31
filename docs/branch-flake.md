# Maintenance fixes on `flake`

Every fix below is one commit on this branch, in the order it was made, so any
of them can be split out or reverted on its own. Each entry says what was
wrong, what changed, and what proves it.

Verified on this branch as a whole: `npm run typecheck` clean, `npm test`
54 files / 329 tests passing, `npm run build` succeeding.

No file under `src/sources/` differs from `master`: the source list and the
adapters are untouched, by his ruling.

## 1. `ci: run on master, the default branch`

`.github/workflows/ci.yml` filtered pushes on `main`. The default branch is
`master`, so push builds never ran; only `pull_request` events did. The filter
now names master.

## 2. `chore: remove the unused coinpay workflow`

`.github/workflows/coinpay.yml` was a sh1pt Actions Fleet scaffold
(`coinpay-invoice@1.0.0`) with no CoinPay integration behind it. It ran on
issue comments, executed `profullstack/coinpaybot@v0` - a mutable major tag -
with `issues: write` and `pull-requests: write`, and passed it three
repository secrets. Removed.

## 3. `chore: remove the unpinned vu1nz PR scan`

`.github/workflows/vu1nz-scan.yml` installed its scanner from a git branch with
no ref or hash (`pip install git+https://github.com/profullstack/vu1nz-gh-actions.git`),
ran on every PR with `pull-requests: write`, wrote the `ENV_FILE` secret to the
runner and exported `ANTHROPIC_API_KEY` from it, and reviewed against `main`,
which does not exist here. Removed rather than pinned: pinning fixes the
supply-chain half, but the scanner would still read every PR diff with write
access, its base branch was wrong, and another workflow covered the same
ground.

## 4. `chore: remove the threatcrush scaffold workflow`

`.github/workflows/threatcrush-scan.yml`, the third sh1pt scaffold. It installs
`@profullstack/threatcrush@latest` - an unpinned `latest` tag - and runs with
`pull-requests: write` and `security-events: write`. Removed, same reasoning as
coinpay. A security gate that can change under the repository's feet is not a
gate.

## 5. `fix: stop ignoring the committed package-lock.json`

`.gitignore` listed `package-lock.json` although the lockfile is tracked and is
what `npm ci` and the nix build consume. Regenerated lockfiles never appeared
in `git status`, so they could drift from `package.json` silently. The rule and
the `!nix/package-lock.json` negation are gone; nothing new is added, both
lockfiles were already tracked.

## 6. `fix: point the WebRTC help links at documentation that exists`

`scripts/ensure-webrtc.cjs` and `scripts/cli-entry.cjs` sent users to
`https://github.com/pseudoshell/torhunt/issues/60`, which does not exist. Both
now point at a new README section, `#webrtc-peers`, which carries the build
instructions and the npm 12 `--allow-scripts` note. `dist/cli.cjs` is generated
by `scripts/postbuild.cjs` and follows on the next build.

## 7. `docs: state that EZTV is browse-only, not searchable`

README only. `src/sources/eztv.ts` returns `[]` for every typed query by
design - EZTV's API serves the latest releases by page and takes no search
parameter - so the README now says EZTV is browse-only and the other TV
sources carry search. The adapter is untouched.

## 8. `fix: build the flake from the checkout, not a tag that does not exist`

`nix/package.nix` pinned `version = "1.12.0"` and fetched tag `v1.12.0`; the
repository has no tags and `package.json` is at 2.0.3, so the flake could not
evaluate. The version now comes from `package.json` and the source is the
checkout that supplies the flake, so no tag, revision or source hash is needed.

Caveat: not verified with `nix build` - nix is not installed in this
environment. `npmDepsHash` was already stale and may need a nix build to report
its current value.

## 9. `fix: pin ip-set to 2.2.0 so npm installs stop aborting`

`npm i -g torhunt` aborted for npm users with a cold cache: `npm error code 127`
in `node_modules/ip-set`, command `sh -c npx only-allow pnpm`, `only-allow:
Permission denied`. `ip-set@3.0.0` is pnpm-only and arrives through
`webtorrent -> load-ip-set -> ip-set`. An npm `overrides` entry now pins
`ip-set` to `2.2.0`, which has no preinstall script.

Compatibility was exercised, not assumed: `load-ip-set@3.0.2` calls
`new IPSet(blocklist)` and `contains(addr)`; with 2.2.0 the same inputs work
(exact IPv4 hit, CIDR hit, miss all correct) and `webtorrent` still imports.
Caveat: ip-set 2 is IPv4-only where ip-set 3 handles IPv6 ranges; IPv6
blocklist entries load but never match. torhunt never sets webtorrent's
`blocklist` option, so this only affects direct webtorrent users.

**This does not fix published installs.** Verified by packing this branch and
running `npm i -g ./torhunt-2.0.3.tgz` in a clean prefix with a cold cache: it
still fails with the same `code 127` in `node_modules/ip-set`. npm applies
`overrides` only for the project being installed into, not for a package that
is itself being installed, so an override in torhunt's own package.json is
invisible to `npm i -g torhunt`. The override is still worth keeping for
contributors installing this repository, but users need one of the options
listed under "Still open".

## 10. `fix: bump safe transitive dependencies within the current major` (reverted)

An earlier commit bumped cross-spawn, ws, semver, ip-address, es-toolkit,
nanoid, postcss, source-map-js and esbuild inside their existing major ranges,
lockfile only. It is reverted: changing what ships is his decision. What the
measurement showed is kept below as a recommendation.

## Recommendation: dependency advisories (measured, not applied)

`npm audit fix` cannot run on this tree - it dies inside npm with
`Cannot read properties of null (reading 'edgesOut')` - so the numbers below
come from resolving those packages directly.

Current state on this branch, unmodified from master: 18 advisories
(2 critical, 12 high, 3 moderate, 1 low).

A safe bump, staying inside the current majors, clears 8 of them - cross-spawn
(critical), ws, es-toolkit, ip-address, nanoid, postcss and source-map-js
(high), and semver (moderate) - leaving 10 (1 critical, 6 high, 2 moderate,
1 low).

What a safe bump would NOT clear, by name:
- Runtime, needs a webtorrent major: `webtorrent`, `ip`, `ip-set`,
  `load-ip-set`, and `bittorrent-tracker` and `torrent-discovery` behind them.
  npm offers no fix without moving webtorrent off 2.x.
- Dev-only: `vite` (critical), `vitest` and `@vitest/mocker` (moderate),
  `esbuild` (low) - cleared by bumping the dev toolchain, which is also a
  dependency decision.

Nothing here is applied.

## 11. `revert: keep the BitTorrented source`

Reverts the earlier removal. The source list does not change: BitTorrented
stays in the registry and in the README exactly as on master.

Recorded, not acted on: its search endpoint answers HTTP 401 from this
environment and asks anonymous callers to sign in, but it works from his own
machine. That makes the 401 specific to a server or datacenter address, not a
dead source, so the source must not be removed or changed on that evidence.
The adapter is untouched.

## 12. `fix: bundle ip-set and load-ip-set so installs stop aborting`

npm applies `overrides` only for the project being installed into, never for a
package being installed as a dependency, so the override above fixes this
repository but not `npm i -g torhunt`. Bundling does reach users: `ip-set`
2.2.0 and `load-ip-set` 3.0.2 are now direct dependencies and both are listed
in `bundleDependencies`, so the tarball ships them pre-resolved and npm never
runs ip-set 3.0.0's pnpm-only preinstall.

Proven on Node 22.24.0 / npm 10.9.9 with a cold npm cache and a clean prefix:
`npm i -g <tarball>` exits 0 with no npm errors, `command -v torhunt` resolves,
`torhunt --version`, `--help` and `torhunt serve` all run, and webtorrent plus
load-ip-set work inside the installed tree (IPv4 exact hit, CIDR hit, miss all
correct).

What bundling means:
- The bundled versions are frozen at what ships in the tarball. npm does not
  re-resolve them for consumers, so updating either means bumping it here and
  republishing. They also bypass semver ranges entirely.
- `ip-set` 2.2.0 is IPv4-only where 3.0.0 handles IPv6 blocklists; IPv6
  entries load but never match. torhunt never sets webtorrent's `blocklist`
  option, so this only affects direct webtorrent users.
- The tarball grows from 55,833 bytes to about 1.77 MB (211 bundled files);
  the installed size is unchanged at about 75 MB, dominated by
  node-datachannel.
- It sidesteps the cause rather than fixing it. If `ip-set` ever publishes a
  3.x without the preinstall, bundling can go.

## Still open

- Dependency advisories: 18 on the tree as it ships. See the recommendation
  section above for what a safe bump would clear and what needs a webtorrent
  major. Nothing applied.
- The ip-set install abort is fixed for users by bundling (section 12). The
  override in section 9 is still useful for anyone installing this repository.
  The longer-term fix is upstream: ip-set publishing a version without its
  pnpm-only preinstall, or moving off webtorrent 2.x.
- BitTorrented answers HTTP 401 from a datacenter address and works from a
  normal connection, so nothing is changed on that evidence.
- Reaching users: the install fix and the link fix only reach them in a new npm
  release. Publishing is a separate decision.
