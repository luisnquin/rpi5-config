{...}: {
  flake.modules.nixos.blackwall = {
    config,
    lib,
    pkgs,
    ...
  }: let
    blackwall = pkgs.callPackage ../../../pkgs/blackwall {};
  in {
    options.services.blackwall.workloads = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = ["skinner.service"];
      description = "cgroups always drawn first, even when stopped: a unit under system.slice or a path under /sys/fs/cgroup. Other services and user slices are discovered.";
    };

    config = {
      # Anything printed lands on tty7 and scrolls the scene. 3 still lets crit through: "Undervoltage detected!".
      boot.consoleLogLevel = lib.mkForce 2;

      environment.systemPackages = [blackwall];

      systemd.services.blackwall = {
        description = "blackwall screensaver on tty7";
        wantedBy = ["multi-user.target"];
        after = ["systemd-user-sessions.service"];
        conflicts = ["getty@tty7.service"];
        serviceConfig = {
          ExecStart = lib.escapeShellArgs ([(lib.getExe blackwall) "--idle" "300" "--night" "1-7"] ++ config.services.blackwall.workloads);
          StandardInput = "tty";
          StandardOutput = "tty";
          TTYPath = "/dev/tty7";
          TTYReset = true;
          TTYVHangup = true;
          DynamicUser = true;
          AmbientCapabilities = ["CAP_SYS_TTY_CONFIG" "CAP_SYSLOG"];
          CapabilityBoundingSet = ["CAP_SYS_TTY_CONFIG" "CAP_SYSLOG"];
          NoNewPrivileges = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          PrivateTmp = true;
          RestrictAddressFamilies = "AF_UNIX";
          Restart = "always";
          RestartSec = 5;
          Nice = 19;
        };
      };
    };
  };
}
