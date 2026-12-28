{
  config,
  lib,
  pkgs,
  identifiers,
  ...
}:

let
  # Run by udev on DRM add/remove. While an eGPU is attached, the built-in
  # GPU's external outputs are forced off: the U2724DE is on both the eGPU's DP
  # and Thunderbolt (for its USB hub), and would otherwise show up twice.
  # Thunderbolt-attached PCI devices are the ones the kernel marks removable.
  egpuOutputs = pkgs.writeShellApplication {
    name = "egpu-outputs";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnugrep
    ];
    text = ''
      state=
      # Only a removal can leave outputs forced off with no eGPU to justify it.
      if [ "''${1-}" = remove ]; then state=detect; fi
      if grep -qsx removable /sys/class/drm/card*/device/removable; then state=off; fi
      if [ -z "$state" ]; then exit 0; fi

      shopt -s nullglob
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

  # GameMode start/end: "high" pins the eGPU's clocks, "auto" hands them back.
  # amdgpu judges clocks by average load, and a CPU-bound game leaves the GPU
  # idle between frames, so on auto it sat near 1 GHz. udev below lets the
  # gamemode group write the setting.
  egpuClocks = pkgs.writeShellApplication {
    name = "egpu-clocks";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      for dev in /sys/class/drm/card*/device; do
        if [ "$(cat "$dev/removable" 2>/dev/null)" = removable ] && [ -w "$dev/power_dpm_force_performance_level" ]; then
          echo "$1" >"$dev/power_dpm_force_performance_level"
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

      # Also on AC without the eGPU: simpler than tracking dock state, at the
      # cost of a warmer laptop on the charger.
      PLATFORM_PROFILE_ON_AC = "performance";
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
  boot.kernelParams = [
    #    "pci=realloc=on"
    "pci=hpbussize=0x33"
    "pci=hpmemsize=16G"
    #    "pci=nocrs"
  ];

  networking.hostName = identifiers.hostName;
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

  users.users.${identifiers.userName} = {
    isNormalUser = true;
    description = identifiers.userDescription;
    extraGroups = [
      "networkmanager"
      "wheel"
      "gamemode" # GameMode's renice
    ];
    shell = pkgs.zsh;
    hashedPasswordFile = "/persist/secrets/${identifiers.userName}.hash";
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

  # Proton uses /dev/ntsync when present, cutting CPU overhead in
  # thread-heavy games; the module isn't autoloaded.
  boot.kernelModules = [ "ntsync" ];

  # Loaded from stage 2, amdgpu finishes setting up an eGPU attached at boot
  # only after GDM has started, so the login screen comes up without it.
  hardware.amdgpu.initrd.enable = true;

  # Bluetooth itself comes from the GNOME module; this only leaves the adapter
  # off at boot, and the Quick Settings toggle still turns it on.
  hardware.bluetooth.powerOnBoot = false;

  # scripts/infra/game runs games under gamemoderun. The default igpu_desiredgov
  # keeps the CPU off the performance governor when the iGPU is the
  # bottleneck, leaving the iGPU more of the shared power budget.
  programs.gamemode = {
    enable = true;
    settings = {
      general.renice = 10;
      custom = {
        start = "${lib.getExe egpuClocks} high";
        end = "${lib.getExe egpuClocks} auto";
      };
    };
  };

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
    python3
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

  environment.sessionVariables = {
    # Increase Mesa RADV shader cache from 1GB to 32GB
    MESA_SHADER_CACHE_MAX_SIZE = "32G";
    # Enable RADV Graphics Pipeline Library for faster async shader compilation
    RADV_PERFTEST = "gpl";
    # Prioritizes the 6700 XT when connected, falls back cleanly to Intel Arc iGPU when unplugged
    MESA_VK_DEVICE_SELECT = "1002:73df";
  };

  # Out-of-store like the Home Manager links, so edits apply without a rebuild.
  # Assumes the checkout at ~/dotfiles, same as home/common.nix.
  systemd.tmpfiles.rules = [
    "L+ /root/.vimrc - - - - ${
      config.users.users.${identifiers.userName}.home
    }/dotfiles/vim-root/.vimrc"
  ];

  # The AppIndicator extension needs its udev rules.
  services.udev.packages = [ pkgs.gnome-settings-daemon ];
  # Connector adds cover boot, where the eGPU's card can register before the
  # built-in GPU's connectors exist.
  # The preferred-primary tag makes GNOME render on the eGPU when it's there at
  # login, instead of copying every frame over Thunderbolt. Unplugging it
  # mid-session then kills the session: log out first. Games follow GNOME onto
  # it, since Mesa defaults to the compositor's GPU.
  # The last rule is for egpu-clocks, run by GameMode as the user.
  services.udev.extraRules = ''
    SUBSYSTEM=="drm", ACTION=="add|remove", ENV{DEVTYPE}=="drm_minor|drm_connector", RUN+="${lib.getExe egpuOutputs} $env{ACTION}"
    SUBSYSTEM=="drm", KERNEL=="card*", ENV{DEVTYPE}=="drm_minor", ATTRS{removable}=="removable", TAG+="mutter-device-preferred-primary"
    SUBSYSTEM=="drm", KERNEL=="card*", ENV{DEVTYPE}=="drm_minor", ACTION=="add", ATTRS{removable}=="removable", DRIVERS=="amdgpu", RUN+="${pkgs.coreutils}/bin/chgrp gamemode /sys%p/device/power_dpm_force_performance_level", RUN+="${pkgs.coreutils}/bin/chmod g+w /sys%p/device/power_dpm_force_performance_level"
  '';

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

  # --operator lets the user run `tailscale up/down` without sudo.
  services.tailscale = {
    enable = true;
    useRoutingFeatures = "client";
    extraSetFlags = [
      "--operator=${identifiers.userName}"
      "--accept-routes"
    ];
  };

  virtualisation.podman = {
    enable = true;
    dockerCompat = true;
    # No Docker-compatible socket here: it exposes the rootful Podman API and
    # its group can become root on the host. Rootless `podman` needs none.
    # Containers on the default network resolve each other by name (compose).
    defaultNetwork.settings.dns_enabled = true;
  };
  systemd.sockets.podman.enable = false;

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
  # Password hash is kept outside the public repo.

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
