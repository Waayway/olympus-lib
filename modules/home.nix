{
  lib,
  hostPlatform,
  umport,
  ...
}:
{
  warnings =
    [ ]
    ++ lib.optional hostPlatform.isServer [ "HOME MANAGER SHOULD ALMOST NEVER BE USED ON A SERVER" ];

  # Only modules/common/ lives here (no *_home.nix files today, so this is a no-op
  # import list) — a host repo with its own home-manager modules passes its own
  # `extraHomeArgs.homeEntry` to mkSystem/mkHome instead of relying on this default.
  imports = umport {
    paths = [ ./common ];
    recursive = true;
    includeHome = true;
  };
}
