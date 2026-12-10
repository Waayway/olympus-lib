# AGENTS.md

`olympus-lib`: the builders, generic helpers and common NixOS modules shared by every
Waayway host. Public. Two sibling repos consume it as a flake input:
`olympus-workstations` (atlas, apollo, hermes, hephaestus) and `olympus-servers`
(the homelab and hosting fleet). This repo has no hosts of its own and nothing here
builds a `nixosConfiguration` — `nix flake check --no-build` and the `checks` output are
the only things that run in this repo.

## Layout

- `flake.nix`: inputs (`nixpkgs`, `nixpkgs-unstable`, `home-manager`, `nixos-hardware`,
  `opnix`, `lodestar`, `nixvim` — every one that declares its own `nixpkgs` input
  follows this flake's `nixpkgs`). Outputs: `lib`, `tools`, `nixosModules`, `checks`.
- `lib/`: `lib/default.nix` imports every file in the directory into one attrset keyed
  by file name (`lib/mkSystem.nix` → `builders.mkSystem`). Files: `mkSystem.nix` (the
  NixOS builder), `mkHome.nix` (home-manager wrapper), `mkUser.nix`, `discoverHosts.nix`
  (reads a `hosts/<category>/<name>.nix` tree into `name -> hostAttrs`), `umport.nix`
  (recursive module importer), `importCurDir.nix`.
- `tools/`: same by-filename pattern, exported as `tools.<name>`. Only the generic
  helpers live here: `color.nix` (the palette) and `fleetFrom.nix` (a host file's
  `fleet` attr → the Lodestar agent's specialArg, read by
  `modules/common/lodestar/agent.nix`). The aggregators (routes, access, monitoring
  targets, public sites, the mail plan) and `mkAppCategory.nix` belong to the host
  repos that actually use them (servers, workstations respectively) — don't add
  anything here that only one host repo's modules call.
- `modules/common/`: every host gets this. `boot console hardware locale lodestar
  networking nix packages shell system users`. No server- or workstation-only option,
  ever — see Rules.
- `modules/common.nix`: every file under `modules/common/` as one module (the same
  pattern as the old monolithic `modules/system.nix`), exported as
  `nixosModules.common`.
- `modules/home.nix`: the home-manager equivalent, scoped to `./common` only (no
  `*_home.nix` files live here today — this repo ships no desktop or server home
  config). `mkHome`'s `homeEntry` default points here; a host repo with its own
  home-manager modules overrides it (see "What a host repo must do").
- `docs/modules.md`: the module-authoring style (options, `mkIf`, the enable-option
  pattern).

## The builder's API (mkSystem)

`lib.mkSystem` is curried twice. The first application is already done by this flake's
`flake.nix` (closes over this repo's own `nixpkgs`, `tools`, `builders`,
`nixosModules`). A host repo calls the result:

```nix
builders.mkSystem {
  repoUrl = "https://github.com/<owner>/<host-repo>"; # required: the Lodestar agent fetches it
  inherit inputs;        # the HOST REPO's own `inputs` (self, nixpkgs-unstable, opnix,
                          # lodestar via `follows`, plus whatever extraModules need —
                          # hermes-agent, nix-darwin, deploy-rs, ...)
  overlays = [ ... ];     # the host repo's own package overlay, if any
  extraModules = [ ... ]; # its workstation/ or server/ module tree, hermes-agent's
                          # NixOS module, anything that used to be hardcoded here
  extraSpecialArgs = { }; # anything extra a host repo's modules need as a specialArg
  extraHomeArgs = { };    # e.g. { homeEntry = ./modules/home.nix; } for a host repo
                          # with its own home-manager modules
} name hostAttrs
```

`mkSystem` no longer imports `inputs.hermes-agent`, `modules/workstation/`, or
`modules/server/` itself — only `nixosModules.common`, `opnix.nixosModules.default` and
`lodestar.nixosModules.default` (every host gets opnix and the Lodestar agent). The host
file format (`system`, `user`, `type`, `tags`, `channel`, `fleet`, `options`, `config`)
is unchanged, and `tools.fleetFrom` reads it exactly as before.

`mkDarwin` and `mkDeployNode` are **not** in this repo: `mkDarwin` only touches
`inputs.nix-darwin`/`nix-homebrew`, both workstation-only inputs, so it ships with
`olympus-workstations`; `mkDeployNode` only touches `inputs.deploy-rs`, a server-only
input, so it ships with `olympus-servers`.

## What a host repo must do

1. Take `olympus-lib` as a flake input; put every input this repo also needs that the
   lib pins (`nixpkgs`, `nixpkgs-unstable`, `home-manager`, `opnix`, `lodestar`) behind
   `inputs.<name>.follows = "olympus-lib/<name>"` — one nixpkgs everywhere.
2. Call `discoverHosts { inherit lib; } ./hosts` over its own `hosts/<category>/` tree.
3. Call `builders.mkSystem { ... } name hostAttrs` per host, passing its own
   `extraModules` (its module tree plus any module that used to be baked into the old
   single-repo `mkSystem`), `overlays`, and `inputs`.
4. Keep "every module is always imported" inside its own tree: its own
   `modules/<root>.nix` imports every file under its own `modules/` on every host of
   that repo; a module switches itself off by condition, never by exclusion.
5. Add its own `AGENTS.md` restating these shared rules plus its own machine table,
   branch/push and verification sections.

## Rules (apply in this repo and in every repo that consumes it)

- **Every module is always imported.** Never exclude a module per host or platform in
  the import list. A module switches its own config off by condition.
- **The folder must match the condition.** `common/` has no host gate; a
  workstation/server-only file lives in that repo's own tree, gated on `!isServer` /
  `isServer` or a feature's own enable option.
- **How a module turns itself off:**
  - Platform: `lib.optionalAttrs hostPlatform.isLinux` / `isDarwin` around the whole
    module, not `mkIf` (options that don't exist on the other platform error even under
    `mkIf false`).
  - Anything else: `config = lib.mkIf <cond> { … };`.
  - Feature modules declare `options.<category>.<module>.enable` and wrap their config
    in `lib.mkIf config.<category>.<module>.enable` (see `docs/modules.md`).
- **Host files are thin:** identity (`system`, `user`, `type`, `tags`, `channel`,
  `fleet`), which modules/categories are enabled (`options`), and a few per-host values
  in `config`. No package lists or platform settings in host files; shared modules are
  the defaults.
- **Never merge attrsets with `//` when both sides can share a top-level key** (`users`,
  `home`, `nix`, `networking`, …): `//` is shallow and silently drops the left side. Use
  `lib.mkMerge`.
- **Formatting:** RFC-style nixfmt from this repo's nixpkgs:
  `$(nix build --no-link --print-out-paths --inputs-from . nixpkgs#nixfmt)/bin/nixfmt <files>`.
- **No git worktrees.** Work in the checkout.
- Commit messages: conventional style (`fix(scope): …`, `feat(lib): …`), no
  `Co-Authored-By` or other AI attribution trailer.
- Ask before pushing unless the user said to push.

## Verifying changes

```sh
nix flake check --no-build --keep-going
```

New files must be `git add`ed before the flake can see them. This repo has no host to
build a toplevel for — a host repo's own `nix eval .#nixosConfigurations.<host>...` is
the real test, and it must evaluate to the same options as before a lib change (compare
options, not `drvPath`s: `system.configurationRevision` embeds the host repo's own git
revision, which always differs).

## Lodestar (fleet manager)

`modules/common/lodestar/agent.nix` turns on `services.lodestar-agent` on every host
whose host file sets `fleet.member = true` (`tools.fleetFrom`). The agent's `repoUrl` is the
`repoUrl` the calling host repo passes to the builder (required): each host repo names its own
git URL, so every agent fetches the repo its host lives in. The agent's `tokenFile` is this
module's own option, `lodestar.agent.tokenFile` (a lib option, not a builder argument, since
it's a per-host path, not a per-repo one) — no default, so a fleet member without it fails
an `assertions` check instead of silently running with no token; the host repo sets it per
host (opnix on a server, a hand-placed file on a workstation — see that repo's own
`docs/lodestar.md`) and passes the SAME token to the server's
`services.lodestar-server.agentTokenFiles.<host>`. The Lodestar *server* (on
`nixos-manager`, `modules/server/lodestar/server.nix`) is not part of this repo.
