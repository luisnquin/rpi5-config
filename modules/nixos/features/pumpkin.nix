{...}: {
  flake.modules.nixos.pumpkin = {pkgs, ...}: {
    services.pumpkin = {
      enable = true;
      # Cross-built on x86_64 and copied over: a native build on the Pi takes hours.
      package =
        (import pkgs.path {
          localSystem = "x86_64-linux";
          crossSystem = pkgs.stdenv.hostPlatform.system;
        }).pumpkin.overrideAttrs (_: prev: {
          # No tagged release speaks Bedrock 1.26.70 yet; 0.2.2 rejects those clients as outdated.
          version = "0.2.2-unstable-2026-12-09";
          src = prev.src.override {
            tag = null;
            rev = "5a392a8e4845d4111f002f17dbb454a8b8cd23bd";
            hash = "sha256-rqlZPASyn5gp1WDibuHlBFgRnEXlWnvONlYjvV0+JDc=";
          };
          cargoHash = "sha256-EI4is4/nKVSzPwSCIFRVc6qT5L1dR9z6He2uxARV8t8=";
          # Bedrock: placing a block took two items, finishing a meal cancelled it.
          patches = (prev.patches or []) ++ [./pumpkin-bedrock-item-use.patch ./pumpkin-bedrock-trace.patch];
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
