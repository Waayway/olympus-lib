# Lodestar agent (github:Waayway/lodestar, module imported in lib/mkSystem.nix and
# lib/mkDarwin.nix) on every host whose host file says `fleet = { member = true; ... };`
# (tools/fleetFrom.nix). The channel comes from the host file (`channel = ...`), default by
# folder: servers stable, workstations unstable. `role` and `location` are the dashboard's
# icon and tag. `lodestar.agent.tokenFile` is the host repo's own option, no default: every
# member must set it (opnix on servers, a hand-placed file on workstations; the host repo's
# own docs/lodestar.md says how). On the Macs the agent is signed with one shared certificate
# (lodestar-agent-signing.pem); opnix fetches its private key, the 1Password document
# "Lodestar Agent Signing Key" (Homelab). See docs/lodestar.md.
{
  lib,
  config,
  fleet,
  user,
  hostPlatform,
  currentSystemName,
  ...
}:
{
  options.lodestar.agent.tokenFile = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    example = "/var/lib/lodestar-agent/token";
    description = ''
      Absolute path to the file holding this host's Lodestar agent token, passed to
      `services.lodestar-agent.tokenFile` (owned and moded as that option requires: see
      the Lodestar agent module). No default, so a fleet member that forgets to set it
      fails evaluation (see the assertion below) instead of silently running
      tokenless. The host repo's own `docs/lodestar.md` says how it is provisioned.
    '';
  };

  config = lib.mkIf fleet.member (
    lib.mkMerge [
      {
        assertions = [
          {
            assertion = config.lodestar.agent.tokenFile != null;
            message = "${currentSystemName}: fleet member host has no lodestar.agent.tokenFile set; the Lodestar agent refuses requests without a token file.";
          }
        ];

        services.lodestar-agent = {
          enable = true;
          user = user.name;
          inherit (fleet)
            channel
            role
            location
            repoUrl
            ;
          managerHost = "nixos-manager";
          tokenFile = config.lodestar.agent.tokenFile;
        };
      }
      (lib.optionalAttrs hostPlatform.isDarwin {
        services.lodestar-agent.macos.stableSigning.certificate =
          builtins.readFile ./lodestar-agent-signing.pem;

        # opnix runs as a launchd daemon after activation, which signs: the first
        # switch fetches the key, the next one signs.
        services.onepassword-secrets = {
          enable = true;
          tokenFile = "/etc/opnix-token";
          users = [ user.name ];
          secrets.lodestarSigningKey = {
            reference = "op://Homelab/Lodestar Agent Signing Key/key.pem";
            kind = "file";
            path = "/var/lib/lodestar-agent/signing/key.pem";
            mode = "0600";
          };
        };
      })
    ]
  );
}
