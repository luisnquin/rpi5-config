{...}: {
  flake.modules.nixos.pumpkin = {
    services.pumpkin = {
      enable = true;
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
