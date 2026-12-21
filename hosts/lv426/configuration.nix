{
  config,
  lib,
  pkgs,
  ...
}:

let
  egpuLib = builtins.readFile ../../scripts/infra/_egpu.sh;

  # Run as root. `tlp performance` would only apply the _AC settings, whose
  # platform profile is "balanced", so performance is set by hand on top of
  # TLP. Subcommands:
  #   game  GameMode start: performance platform profile.
  #   tlp   GameMode end, eGPU removal: back to TLP's settings, then sync.
  #   sync  After anything that runs TLP, and on eGPU add: performance
  #         platform profile and EPP while an eGPU is attached.
  powerMode = pkgs.writeShellApplication {
    name = "power-mode";
    runtimeInputs = [
      config.services.tlp.package
      pkgs.coreutils
    ];
    text = egpuLib + ''
      # On battery it would only drain faster.
      on_ac() {
        local supply
        for supply in /sys/class/power_supply/*; do
          if [ "$(cat "$supply/type")" = Mains ] && [ "$(cat "$supply/online")" = 1 ]; then
            return 0
          fi
        done
        return 1
      }

      # Only writes on change: sync runs on every power_supply event.
      set_value() {
        if [ "$(cat "$2")" != "$1" ]; then
          # EPP is read-only under GameMode's performance governor, which
          # already implies performance.
          echo "$1" >"$2" || true
        fi
      }

      performance() {
        set_value performance /sys/firmware/acpi/platform_profile
      }

      sync_egpu() {
        if egpu_card >/dev/null && on_ac; then
          performance
          for epp in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do
            set_value performance "$epp"
          done
        fi
      }

      case "''${1-}" in
        game) if on_ac; then performance; fi ;;
        tlp)
          tlp start
          sync_egpu
          ;;
        sync) sync_egpu ;;
        *)
          echo "usage: power-mode game|tlp|sync" >&2
          exit 2
          ;;
      esac
    '';
  };

  # Run by udev on DRM add/remove. While an eGPU is attached, the built-in
  # GPU's external outputs are forced off: the U2724DE is on both the eGPU's DP
  # and Thunderbolt (for its USB hub), and would otherwise show up twice.
  egpuOutputs = pkgs.writeShellApplication {
    name = "egpu-outputs";
    runtimeInputs = [ pkgs.coreutils ];
    text = egpuLib + ''
      shopt -s nullglob
      state=
      # Only a removal can leave outputs forced off with no eGPU to justify it.
      if [ "''${1-}" = remove ]; then state=detect; fi
      if egpu_card >/dev/null; then state=off; fi
      if [ -z "$state" ]; then exit 0; fi

      for status in /sys/class/drm/card*-*/status; do
        connector=''${status%/status}
        case ''${connector##*/} in card*-eDP-* | card*-Writeback-*) continue ;; esac
        if [ "$(cat "$connector/device/device/removable" 2>/dev/null)" != removable ]; then
          # Forcing a daisy-chain root off removes its MST connectors mid-loop.
          echo "$state" >"$status" || true
        fi
      done
    '';
  };
in
{
  imports = [
    ./hardware-configuration.nix
    ./disko.nix
  ];

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # Everything comes from the flake; NIX_PATH and the registry already point
  # at its pinned nixpkgs, so the installer's root channel is dead weight.
  nix.channel.enable = false;

  # Same 30-day window as home/darwin.nix's launchd job.
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  services.power-profiles-daemon.enable = false;
  # The battery charge limit is set in the BIOS, not here.
  services.tlp = {
    enable = true;
    settings = {
      CPU_DRIVER_OPMODE_ON_AC = "active";
      CPU_DRIVER_OPMODE_ON_BAT = "active";
      # With intel_pstate active, the governor is nominal; EPP does the work.
      CPU_SCALING_GOVERNOR_ON_AC = "powersave";
      CPU_SCALING_GOVERNOR_ON_BAT = "powersave";
      CPU_ENERGY_PERF_POLICY_ON_AC = "balance_performance";
      CPU_ENERGY_PERF_POLICY_ON_BAT = "balance_power";
      CPU_BOOST_ON_AC = 1;
      CPU_BOOST_ON_BAT = 1; # responsiveness over battery life
      CPU_HWP_DYN_BOOST_ON_AC = 1;
      CPU_HWP_DYN_BOOST_ON_BAT = 0;

      PLATFORM_PROFILE_ON_AC = "balanced";
      PLATFORM_PROFILE_ON_BAT = "low-power";

      PCIE_ASPM_ON_AC = "default";
      PCIE_ASPM_ON_BAT = "powersupersave";
      RUNTIME_PM_ON_AC = "on";
      RUNTIME_PM_ON_BAT = "auto";

      WIFI_PWR_ON_AC = "off";
      WIFI_PWR_ON_BAT = "on";
    };
  };

  boot.loader.systemd-boot.enable = true;
  # The ESP is 1 GB and linuxPackages_latest adds a kernel to it on most
  # updates; uncapped, old entries eventually fill it and switches fail.
  boot.loader.systemd-boot.configurationLimit = 10;
  # The editor lets anyone at the boot menu add init=/bin/sh for a root shell.
  boot.loader.systemd-boot.editor = false;
  # Mode 6 is this firmware's readable font on the 2880x1920 panel, but
  # consoleMode's enum doesn't allow "6", so patch loader.conf afterwards.
  boot.loader.systemd-boot.extraInstallCommands = ''
    ${pkgs.gnused}/bin/sed -i 's/^console-mode .*/console-mode 6/' \
      ${config.boot.loader.efi.efiSysMountPoint}/loader/loader.conf
  '';
  boot.loader.timeout = 1;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.kernelPackages = pkgs.linuxPackages_latest;

  networking.hostName = "workstation";
  networking.networkmanager.enable = true;

  time.timeZone = "Europe/Madrid";

  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "es_ES.UTF-8";
    LC_IDENTIFICATION = "es_ES.UTF-8";
    LC_MEASUREMENT = "es_ES.UTF-8";
    LC_MONETARY = "es_ES.UTF-8";
    LC_NAME = "es_ES.UTF-8";
    LC_NUMERIC = "es_ES.UTF-8";
    LC_PAPER = "es_ES.UTF-8";
    LC_TELEPHONE = "es_ES.UTF-8";
    LC_TIME = "es_ES.UTF-8";
  };

  services.displayManager.gdm.enable = true;
  services.desktopManager.gnome.enable = true;

  services.xserver.xkb = {
    layout = "us";
    variant = "altgr-intl";
  };

  services.printing.enable = true;

  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  users.users.user = {
    isNormalUser = true;
    description = "User";
    extraGroups = [
      "networkmanager"
      "wheel"
      "podman" # the docker-compatible socket below
      "gamemode" # GameMode's renice
    ];
    shell = pkgs.zsh;
    packages = with pkgs; [
      telegram-desktop
      spotify
    ];
  };

  # zsh/.zshrc sets its own prompt and runs compinit with a cached dump.
  programs.zsh = {
    enable = true;
    enableGlobalCompInit = false;
    promptInit = "";
  };

  programs.firefox.enable = true;

  # The module, not the package: it adds the 32-bit graphics drivers and
  # controller udev rules.
  programs.steam = {
    enable = true;
    # steamwebhelper's container can't see /run/current-system, so without the
    # theme in Steam's own /usr it falls back to the tiny core X cursor.
    extraPackages = [ pkgs.adwaita-icon-theme ];
  };

  # Games run through scripts/infra/game, which sizes gamescope for the primary
  # display. No capSysNice: its setcap wrapper fails inside Steam's bubblewrap
  # sandbox.
  programs.gamescope.enable = true;

  # Proton uses /dev/ntsync when present, cutting CPU overhead in
  # thread-heavy games; the module isn't autoloaded.
  boot.kernelModules = [ "ntsync" ];

  # Loaded from stage 2, amdgpu finishes setting up an eGPU attached at boot
  # only after GDM has started, so the login screen comes up without it.
  hardware.amdgpu.initrd.enable = true;

  # scripts/infra/game runs games under gamemoderun. The default igpu_desiredgov
  # keeps the CPU off the performance governor when the iGPU is the
  # bottleneck, leaving the iGPU more of the shared power budget.
  programs.gamemode = {
    enable = true;
    settings = {
      general.renice = 10;
      custom = {
        start = "${config.security.wrapperDir}/sudo -n ${lib.getExe powerMode} game";
        end = "${config.security.wrapperDir}/sudo -n ${lib.getExe powerMode} tlp";
      };
    };
  };
  security.sudo.extraRules = [
    {
      users = [ "user" ];
      commands = [
        {
          command = lib.getExe powerMode;
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];

  nixpkgs.config.allowUnfree = true;

  # Tools shared with the Mac live in home/common.nix.
  environment.systemPackages = with pkgs; [
    vim # root's editor (vim-root below)
    shfmt # vim-root/.vimrc's formatprg; root doesn't get the user's Home Manager packages
    wget
    dnsutils
    curl
    git # flakes need git for root's `nixos-rebuild --flake`
    htop
    mpv
    rsync
    nextcloud-client
    proton-vpn
    google-chrome # Firefox stays the default (xdg.mime below)
    # The startup bus scan registers an item whose connection owns no SNI name
    # (vicinae's, even with its tray off) with an undefined service, breaking
    # the item list; Steam then falls back to a second, legacy icon. Falling
    # back to the unique bus name keeps the list valid.
    (gnomeExtensions.appindicator.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        substituteInPlace statusNotifierWatcher.js \
          --replace-fail "?? services[0];" "?? services[0] ?? name;"
      '';
    }))
    gnomeExtensions.maximize-window-into-new-workspace
    # Also in home/common.nix: polkit only reads actions from the system
    # profile, and fingerprint Quick Unlock needs KeePassXC's.
    keepassxc
  ];

  # Out-of-store like the Home Manager links, so edits apply without a rebuild.
  # Assumes the checkout at ~/dotfiles, same as home/common.nix.
  systemd.tmpfiles.rules = [
    "L+ /root/.vimrc - - - - ${config.users.users.user.home}/dotfiles/vim-root/.vimrc"
  ];

  # The AppIndicator extension needs its udev rules.
  services.udev.packages = [ pkgs.gnome-settings-daemon ];
  # Connector adds cover boot, where the eGPU's card can register before the
  # built-in GPU's connectors exist.
  # The preferred-primary tag makes GNOME render on the eGPU when it's there at
  # login, instead of copying every frame over Thunderbolt. Unplugging it
  # mid-session then kills the session: log out first.
  # The power_supply rule runs after TLP's own `tlp auto` (85-tlp.rules) for
  # the same event.
  services.udev.extraRules = ''
    SUBSYSTEM=="drm", ACTION=="add|remove", ENV{DEVTYPE}=="drm_minor|drm_connector", RUN+="${lib.getExe egpuOutputs} $env{ACTION}"
    SUBSYSTEM=="drm", KERNEL=="card*", ENV{DEVTYPE}=="drm_minor", ATTRS{removable}=="removable", TAG+="mutter-device-preferred-primary"
    SUBSYSTEM=="drm", KERNEL=="card*", ENV{DEVTYPE}=="drm_minor", ACTION=="add", ATTRS{removable}=="removable", RUN+="${lib.getExe powerMode} sync"
    SUBSYSTEM=="drm", KERNEL=="card*", ENV{DEVTYPE}=="drm_minor", ACTION=="remove", RUN+="${lib.getExe powerMode} tlp"
    SUBSYSTEM=="power_supply", ACTION=="change", RUN+="${lib.getExe powerMode} sync"
  '';
  # TLP also reapplies its settings on boot and resume.
  systemd.services.tlp.serviceConfig.ExecStartPost = "${lib.getExe powerMode} sync";
  systemd.services.tlp-sleep.serviceConfig.ExecStopPost = "${lib.getExe powerMode} sync";

  # GNOME's terminal (e.g. Files' "Open in Terminal"). Ghostty comes from
  # home/linux.nix.
  xdg.terminal-exec = {
    enable = true;
    settings.default = [ "com.mitchellh.ghostty.desktop" ];
  };

  # Chrome would otherwise claim these.
  xdg.mime.defaultApplications = {
    "text/html" = "firefox.desktop";
    "x-scheme-handler/http" = "firefox.desktop";
    "x-scheme-handler/https" = "firefox.desktop";
    "x-scheme-handler/about" = "firefox.desktop";
    "x-scheme-handler/unknown" = "firefox.desktop";
  };

  # --operator lets user run `tailscale up/down` without sudo.
  services.tailscale = {
    enable = true;
    useRoutingFeatures = "client";
    extraSetFlags = [
      "--operator=user"
      "--accept-routes"
    ];
  };

  virtualisation.podman = {
    enable = true;
    dockerCompat = true;
    dockerSocket.enable = true; # for docker-API clients such as k3d
    # Containers on the default network resolve each other by name (compose).
    defaultNetwork.settings.dns_enabled = true;
  };

  # ---- Read-only /etc ----
  # /etc is built from this config and mounted read-only; the overrides below
  # move or disable the services that would write to it.
  system.etc.overlay = {
    enable = true;
    mutable = false;
  };
  # passwd/shadow/group live in /var/lib/nixos, bind-mounted into /etc.
  services.userborn.enable = true;
  users.mutableUsers = false;
  # Outside the repo because the repo is public.
  users.users.user.hashedPasswordFile = "/persist/secrets/user.hash";

  # resolvconf rewrites /etc/resolv.conf at runtime; resolved serves it from /run.
  services.resolved.enable = true;
  # LLMNR answers on every network; avahi's mDNS already covers .local names.
  services.resolved.settings.Resolve.LLMNR = "false";

  # Saved Wi-Fi and VPN profiles; the default is under /etc.
  networking.networkmanager.settings.keyfile.path = "/var/lib/NetworkManager/system-connections";

  # The unit's ExecStartPre chowns this file, which fails on a read-only /etc
  # and takes Wi-Fi down. NetworkManager uses D-Bus, so it can stay empty.
  systemd.services.wpa_supplicant.serviceConfig.ExecStartPre = lib.mkForce [ ];
  environment.etc."wpa_supplicant/imperative.conf".text = "";

  # ConfigurationDirectory= makes systemd mkdir under /etc, which fails here.
  # Neither service writes there. mkForce only for avahi, whose value comes
  # from the NixOS module rather than the package's unit.
  systemd.services.avahi-daemon.serviceConfig.ConfigurationDirectory = lib.mkForce "";
  systemd.services.colord.serviceConfig.ConfigurationDirectory = "";

  # ---- Ephemeral root ----
  # / is a tmpfs (disko.nix); only /nix, /home and the paths below survive a
  # reboot.
  fileSystems =
    let
      # Mounted in the initrd: userborn needs /var/lib/nixos for stable UIDs
      # and systemd reads /etc/machine-id at startup. A missing source fails
      # the boot, so create it under /persist before adding a path here.
      persist = path: {
        device = "/persist${path}";
        fsType = "none";
        options = [ "bind" ];
        depends = [ "/persist" ];
        neededForBoot = true;
      };
    in
    {
      "/persist".neededForBoot = true;
    }
    // lib.genAttrs [
      # A new ID every boot would split the journal and change the DHCP client ID.
      "/etc/machine-id"
      "/var/lib/nixos"
      "/var/lib/userborn"
      "/var/lib/systemd"
      "/var/log"
      "/var/lib/NetworkManager"
      "/var/lib/bluetooth"
      "/var/lib/tailscale"
      "/var/lib/containers"
      "/var/lib/fprint"
      "/var/lib/boltd"
      "/var/lib/cups"
      "/var/lib/AccountsService"
      "/var/lib/colord"
      "/var/lib/fwupd"
      "/var/lib/upower"
      "/var/lib/private" # DynamicUser= services
      "/var/db/sudo" # otherwise sudo lectures after every boot
    ] persist;

  # Install-time release, not the running one; don't bump it on upgrades.
  # https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion
  system.stateVersion = "26.11";
}
