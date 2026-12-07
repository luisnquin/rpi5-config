{...}: {
  flake.modules.nixos.pumpkin = {pkgs, ...}: {
    services.pumpkin = {
      enable = true;
      # Cross-built on x86_64 and copied over: a native build on the Pi takes hours.
      package =
        (import pkgs.path {
          localSystem = "x86_64-linux";
          crossSystem = pkgs.stdenv.hostPlatform.system;
        }).pumpkin.overrideAttrs (finalAttrs: prev: {
          src = prev.src.override {
            tag = finalAttrs.version;
            hash = "sha256-tARFL+GYHaw+zNIQeKpOBRkEVkvWZ2grFZji1aa9FCA=";
          };
          cargoHash = "sha256-vXtHZF3yVoaeKpJKKvaoK+pnAI/fkrMH9uCM3eoSb4g=";
          doCheck = false;
          env =
            prev.env
            // {
              PUMPKIN_MINECRAFT_SERVER_JAR = pkgs.fetchurl {
                url = "https://piston-data.mojang.com/v1/objects/33680f5f2ac32864d6d7cf5e56a705fdb3e05f4c/server.jar";
                sha1 = "33680f5f2ac32864d6d7cf5e56a705fdb3e05f4c";
              };
            };
        });
      openFirewall = true;
      settings = {
        networking = {
          bedrock.enabled = true;
          java.enabled = false;
          query.enabled = false;
        };
        telemetry.enabled = false;
      };
    };

    # openFirewall only covers UDP; NetherNet clients (1.26.51+) signal over TCP on the game port and discover LAN games on UDP 7551.
    networking.firewall.allowedTCPPorts = [19132];
    networking.firewall.allowedUDPPorts = [7551];
  };
}
