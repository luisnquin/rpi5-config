{inputs, ...}: {
  flake.modules.nixos.chi = {
    config,
    lib,
    pkgs,
    ...
  }: let
    port = 8377;
    origin = "http://127.0.0.1:${toString port}";

    phone = pkgs.callPackage "${inputs.nixos-config}/pkgs/phone" {};
    phoneConfig = (pkgs.formats.toml {}).generate "phone-config.toml" {hosts.rose.enable = true;};
    chiPhone = pkgs.writeShellScriptBin "phone" ''
      # A non-localhost socket stops adb from starting its own server, so chi borrows luisnquin's server and its authorized key.
      ADB_SERVER_SOCKET=tcp:127.0.0.1:5037 XDG_CONFIG_HOME=${pkgs.linkFarm "chi-phone" {"phone/config.toml" = phoneConfig;}} exec ${phone}/bin/phone "$@"
    '';

    tailnetCerts = pkgs.writeShellApplication {
      name = "chi-tailnet-certs";
      runtimeInputs = [config.services.tailscale.package pkgs.jq];
      text = ''
        tailscale status --json | jq -e '.CertDomains | length > 0' >/dev/null && exit 0
        echo "chi-tailnet: tailscale reports no HTTPS cert domain; enable HTTPS certificates in the Tailscale admin" >&2
        exit 1
      '';
    };

    ntfy = pkgs.writeShellApplication {
      name = "ntfy";
      runtimeInputs = [pkgs.curl pkgs.jq];
      text = ''
        event=$(cat)
        click=$(printf '%s' "$event" | jq -r '.url // empty')
        priority=default
        case "$(printf '%s' "$event" | jq -r .type)" in
          issue.new | issue.regressed | build.failed) priority=high ;;
        esac
        printf '%s' "$event" \
          | jq -r '[.type, .repo // .project, .version // .title, .culprit] | map(select(. and . != "")) | join(" ")' \
          | curl -fsS --max-time 10 -H "Title: chi $(printf '%s' "$event" | jq -r .org)" \
            -H "Priority: $priority" ''${click:+-H "Click: $click"} \
            --data-binary @- http://nyx:2586/notifications >/dev/null
      '';
    };
  in {
    imports = [inputs.agenix.nixosModules.default inputs.chi.nixosModules.default];

    nixpkgs.overlays = [(_: prev: {llm-agents = inputs.llm-agents.packages.${prev.stdenv.hostPlatform.system};})];

    nix.settings = {
      extra-substituters = ["https://cache.numtide.com"];
      extra-trusted-public-keys = ["niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="];
    };

    environment.systemPackages = [config.services.chi.package pkgs.sqlite];

    age.secrets = {
      cloudflared-chimera.file = ../../../secrets/cloudflared-chimera.age;
      chi-github.file = ../../../secrets/chi-github.age;
      chi-builder.file = ../../../secrets/chi-builder.age;
      chi-android-keystore.file = ../../../secrets/chi-android-keystore.age;
      chi-android-keystore-pass.file = ../../../secrets/chi-android-keystore-pass.age;
      upgrade-debug-keystore.file = ../../../secrets/upgrade-debug-keystore.age;
      upgrade-debug-keystore-pass.file = ../../../secrets/upgrade-debug-keystore-pass.age;
      repbit-dev-api-url.file = ../../../secrets/repbit-dev-api-url.age;
      chi-env.file = ../../../secrets/chi-env.age;
      sevastopol-senv.file = ../../../secrets/sevastopol-senv.age;
      sevastopol-expo-token.file = ../../../secrets/sevastopol-expo-token.age;
      sevastopol-qa-keystore.file = ../../../secrets/sevastopol-qa-keystore.age;
      sevastopol-qa-keystore-pass.file = ../../../secrets/sevastopol-qa-keystore-pass.age;
      sevastopol-qa-key-pass.file = ../../../secrets/sevastopol-qa-key-pass.age;
    };

    programs.ssh.knownHosts.rose.publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGTu/1lclZJL4iiAtG4jEtScWDtAYdyvGHVQ6Co98074";

    programs.ssh.extraConfig = ''
      Match host rose localuser chi
        User chi-builder
        IdentityFile /run/credentials/chi.service/ssh-key
        IdentitiesOnly yes
    '';

    services.cloudflared = {
      enable = true;
      tunnels."8197aee8-115d-4af3-abaa-bbd9ae1fb596" = {
        credentialsFile = config.age.secrets.cloudflared-chimera.path;
        default = "http_status:404";
        ingress = {
          "chi.nshard.com" = origin;
          # Senders built before the rename still report here.
          "chimera.nshard.com" = origin;
        };
      };
    };

    # DNS comes from tailscale, which lags network-online at boot; 100ms restarts hit the start limit first.
    systemd.services."cloudflared-tunnel-8197aee8-115d-4af3-abaa-bbd9ae1fb596".serviceConfig.RestartSec = 5;

    services.chi = {
      enable = true;
      url = "https://chi.nshard.com";
      listen = "127.0.0.1:${toString port}";
      hooks.ntfy = lib.getExe ntfy;
      agents = [pkgs.llm-agents.claude-code pkgs.llm-agents.codex];
      githubSecretFile = config.age.secrets.chi-github.path;
      environmentFile = config.age.secrets.chi-env.path;
      sshKeyFile = config.age.secrets.chi-builder.path;
      credentials = {
        "0xc000022070.chi.staging.keystore" = config.age.secrets.chi-android-keystore.path;
        "0xc000022070.chi.staging.keystore-password" = config.age.secrets.chi-android-keystore-pass.path;
        "0xc000022070.upgrade.development.keystore" = config.age.secrets.upgrade-debug-keystore.path;
        "0xc000022070.upgrade.development.keystore-password" = config.age.secrets.upgrade-debug-keystore-pass.path;
        "luisnquin.repbit.development.keystore" = config.age.secrets.upgrade-debug-keystore.path;
        "luisnquin.repbit.development.keystore-password" = config.age.secrets.upgrade-debug-keystore-pass.path;
        "luisnquin.repbit.development.api-url" = config.age.secrets.repbit-dev-api-url.path;
        "cuentacero.sevastopol.senv" = config.age.secrets.sevastopol-senv.path;
        "cuentacero.sevastopol.expo-token" = config.age.secrets.sevastopol-expo-token.path;
        "cuentacero.sevastopol.staging.keystore" = config.age.secrets.sevastopol-qa-keystore.path;
        "cuentacero.sevastopol.staging.keystore-password" = config.age.secrets.sevastopol-qa-keystore-pass.path;
        "cuentacero.sevastopol.staging.key-password" = config.age.secrets.sevastopol-qa-key-pass.path;
      };
      builders = [
        {
          name = "nyx";
          ssh = "ssh://chi-builder@nyx:357";
          system = "x86_64-linux";
          nix = "/run/current-system/sw/bin/nix";
        }
        {
          name = "rose";
          ssh = "chi-builder@rose";
          system = "aarch64-darwin";
          nix = "/nix/var/nix/profiles/default/bin/nix";
        }
      ];
      knownHosts = lib.concatMapStrings (h: "${lib.concatStringsSep "," h.hostNames} ${h.publicKey}\n") (
        lib.filter (h: lib.elem "rose" h.hostNames || lib.elem "[nyx]:357" h.hostNames) (lib.attrValues config.programs.ssh.knownHosts)
      );
      extraPackages = [chiPhone pkgs.android-tools];
    };

    systemd.services.chi-tailnet = {
      description = "chi on the tailnet over tailscale serve";
      wantedBy = ["multi-user.target"];
      after = ["tailscaled.service"];
      wants = ["tailscaled.service"];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        TimeoutStartSec = 60;
        ExecCondition = lib.getExe tailnetCerts;
        ExecStart = "${lib.getExe config.services.tailscale.package} serve --bg --https=443 ${origin}";
        ExecStop = "${lib.getExe config.services.tailscale.package} serve --https=443 off";
      };
    };

    systemd.services.chi = {
      environment = {
        # glibc otherwise keeps a freed 19 MiB password hash resident.
        MALLOC_ARENA_MAX = "1";
        MALLOC_MMAP_THRESHOLD_ = "65536";
        MALLOC_TRIM_THRESHOLD_ = "65536";
        # Recipes on chimera call adb directly; this points them at luisnquin's server, which holds the handset.
        ADB_SERVER_SOCKET = "tcp:127.0.0.1:5037";
      };
      serviceConfig = {
        Restart = lib.mkForce "always";
        RestartSec = 5;
      };
    };
  };
}
