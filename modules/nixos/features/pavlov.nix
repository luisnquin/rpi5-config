{inputs, ...}: {
  flake.modules.nixos.pavlov = {
    config,
    lib,
    pkgs,
    ...
  }: let
    # The Pi 5 gangs VBUS across all four onboard ports: it only drops once every root hub is off.
    usbPower = pkgs.writeShellApplication {
      name = "usb-power";
      runtimeInputs = [pkgs.uhubctl];
      text = ''
        case "''${1-}" in 0 | 1) ;; *) echo "usage: usb-power 0|1" >&2; exit 64 ;; esac
        for hub in 1 2 3 4; do uhubctl -l "$hub" -a "$1" >/dev/null; done
      '';
    };

    power = state: "${config.security.wrapperDir}/sudo ${lib.getExe usbPower} ${state}";
    phone = pkgs.callPackage "${inputs.nixos-config}/pkgs/phone" {};

    # Nobody is there to answer the prompt on a timer; every other agent on chimera still asks.
    phoneConfig = (pkgs.formats.toml {}).generate "phone-config.toml" {devices.pavlov.consent = false;};

    pavlovRecover = pkgs.writeShellApplication {
      name = "pavlov-recover";
      runtimeInputs = [phone pkgs.android-tools pkgs.bash];
      text = ''
        ${power "1"}
        timeout 60 adb wait-for-usb-device
        phone device pin pavlov
      '';
    };

    pavlovCharge = pkgs.writeShellApplication {
      name = "pavlov-charge";
      runtimeInputs = [(pkgs.callPackage ../../../pkgs/skinner {}) phone pkgs.android-tools pkgs.bash pavlovRecover];
      text = ''
        if [[ $(skinner status) == running* ]]; then
          echo "action=on reason=skinner-running"
          exec ${power "1"}
        fi
        trap 'phone release -t pavlov >/dev/null 2>&1' EXIT

        battery=$(phone run -t pavlov -- adb shell '
          # 0: never force the screen on; lit, it can drain faster than USB charges. Skinner sets 7 for its runs.
          settings put global stay_on_while_plugged_in 0
          # Milliseconds without a touch before the screen sleeps: 10 min, so agents can pause between taps.
          settings put system screen_off_timeout 600000
          dumpsys battery
        ' </dev/null | tr -d '\r') || battery=
        level=$(sed -n 's/^ *level: *//p' <<<"$battery")
        transports=$(adb devices -l | grep -c ' device .*model:MAR_LX3Bm' || true)
        state="level=''${level:-?} usb_powered=$(sed -n 's/^ *USB powered: *//p' <<<"$battery") transports=$transports"
        if [[ ! $level =~ ^[0-9]+$ ]] && ((transports > 0)); then
          echo "$state action=on reason=busy"
          ${power "1"}
        elif [[ ! $level =~ ^[0-9]+$ ]]; then
          echo "$state action=recover"
          pavlov-recover
        elif ((level >= 80)); then
          echo "$state action=off"
          ${power "0"}
        elif ((level <= 40)); then
          echo "$state action=on"
          ${power "1"}
        else
          echo "$state action=hold"
        fi
      '';
    };
  in {
    # skinner drives pavlov over USB without a seat, so uaccess never grants it.
    services.udev.extraRules = ''
      SUBSYSTEM=="usb", ATTR{idVendor}=="12d1", ATTR{serial}=="X9F4C20115001536", OWNER="luisnquin"
    '';

    environment.systemPackages = [usbPower];

    systemd.services.skinner.path = [pavlovRecover];

    security.sudo.extraRules = [
      {
        users = ["luisnquin"];
        commands = [
          {
            command = lib.getExe usbPower;
            options = ["NOPASSWD"];
          }
        ];
      }
    ];

    systemd.services.pavlov-charge = {
      description = "pavlov battery charge window";
      environment = {
        PHONE_AGENT = "pavlov-charge";
        XDG_CONFIG_HOME = "${pkgs.linkFarm "pavlov-charge-phone" {"phone/config.toml" = phoneConfig;}}";
      };
      serviceConfig = {
        Type = "oneshot";
        User = "luisnquin";
        ExecStart = lib.getExe pavlovCharge;
      };
    };

    systemd.timers.pavlov-charge = {
      wantedBy = ["timers.target"];
      timerConfig = {
        OnBootSec = "2min";
        OnUnitActiveSec = "5min";
      };
    };
  };
}
