# Every file under modules/common/, as one module (same pattern as the old
# modules/system.nix, scoped to only what the lib owns). Exported as
# `nixosModules.common`; a host repo's own modules (workstation/server) come in
# through mkSystem's `extraModules`, not through this file.
{ umport, ... }:
{
  imports = umport {
    paths = [ ./common ];
    recursive = true;
    includeHome = false;
  };
}
