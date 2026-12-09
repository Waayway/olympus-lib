# olympus-lib

The builders, generic helpers and common NixOS modules shared by every host in the
`olympus-*` split of [Waayway/nixos-config](https://github.com/Waayway/nixos-config):

- `olympus-workstations` (atlas, apollo, hermes, hephaestus)
- `olympus-servers` (the homelab and hosting fleet)

Each of those takes this flake as an input and calls `lib.mkSystem` (or, on the Macs,
`mkDarwin` — that builder ships with `olympus-workstations` instead, since it's the only
consumer of the darwin-only inputs) with its own host tree, modules and overlays. This
repo has no hosts of its own; see `AGENTS.md` for the builder's API and what a host repo
must do to consume it.

## What's exported

- `lib.mkSystem`, `lib.mkHome`, `lib.mkUser`, `lib.discoverHosts`, `lib.umport`,
  `lib.importCurDir`
- `tools.color`, `tools.fleetFrom`
- `nixosModules.common` — every file under `modules/common/`, as one module
- `checks` — a small evaluation check of `tools.fleetFrom`

## History

Filtered from `Waayway/nixos-config` (`git filter-repo`, 2026-12-09) to only the paths
that make up this repo, so `git blame` on anything here still points at the real commit
that wrote it. The full, unfiltered history (every host, every commit) stays at
`Waayway/nixos-config`.
