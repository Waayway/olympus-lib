# Evaluation check of tools.fleetFrom (lib/mkSystem.nix's one named dependency, per the
# phase 3 brief): non-members, members, the servers/workstations default channel, a
# host-file channel override, and a member missing a required field failing eval.
{
  pkgs,
  lib,
  tools,
}:
let
  fleetFrom = tools.fleetFrom;

  nonMember = fleetFrom {
    name = "plain";
    machineOptions = {
      category = "servers";
    };
  };

  member = fleetFrom {
    name = "router";
    machineOptions = {
      category = "servers";
      fleet = {
        member = true;
        role = "server";
        location = "home";
      };
    };
  };

  workstationDefault = fleetFrom {
    name = "hermes";
    machineOptions = {
      category = "workstations";
      fleet = {
        member = true;
        role = "workstation";
        location = "home";
      };
    };
  };

  channelOverride = fleetFrom {
    name = "themis";
    machineOptions = {
      category = "servers";
      channel = "stable";
      fleet = {
        member = true;
        role = "server";
        location = "hetzner";
      };
    };
  };

  missingRole = fleetFrom {
    name = "bad";
    machineOptions = {
      category = "servers";
      fleet = {
        member = true;
        location = "home";
      };
    };
  };

  ok = v: (builtins.tryEval (builtins.deepSeq v v)).success;
in
assert nonMember.member == false;
assert nonMember.channel == "stable";
assert member.member == true;
assert member.role == "server";
assert member.channel == "stable";
assert workstationDefault.channel == "unstable";
assert channelOverride.channel == "stable";
assert !ok missingRole;
pkgs.runCommand "fleet-from" { } "touch $out"
