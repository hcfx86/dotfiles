{
  config,
  lib,
  pkgs,
  ...
}:

let
  # Run as root by GameMode's hooks (see programs.gamemode and the sudo rule).
  # TLP's own `tlp performance` only applies the _AC settings, whose platform
  # profile is "balanced", so this sets the profile directly and `off` hands
  # control back to TLP.
  gamingPower = pkgs.writeShellApplication {
    name = "gaming-power";
    runtimeInputs = [ config.services.tlp.package ];
    text = ''
      case "''${1-}" in
        on)
          # Plugged in only; on battery it would just drain faster.
          for supply in /sys/class/power_supply/*; do
            if [ "$(cat "$supply/type")" = Mains ] && [ "$(cat "$supply/online")" = 1 ]; then
              echo performance >/sys/firmware/acpi/platform_profile
            fi
          done
          ;;
        off) tlp start ;;
        *)
          echo "usage: gaming-power on|off" >&2
          exit 2
          ;;
      esac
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

  # Old generations keep their packages in the store indefinitely otherwise.
  # Rollbacks only reach back 30 days. Same window as home/darwin.nix.
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  # ---- Power management: TLP (replaces GNOME's power-profiles-daemon) ----
  services.power-profiles-daemon.enable = false;
  services.tlp = {
    enable = true;
    settings = {
      # CPU (intel_pstate active + HWP energy/performance preference)
      CPU_DRIVER_OPMODE_ON_AC = "active";
      CPU_DRIVER_OPMODE_ON_BAT = "active";
      CPU_SCALING_GOVERNOR_ON_AC = "powersave"; # with intel_pstate active, EPP does the real work
      CPU_SCALING_GOVERNOR_ON_BAT = "powersave";
      CPU_ENERGY_PERF_POLICY_ON_AC = "balance_performance";
      CPU_ENERGY_PERF_POLICY_ON_BAT = "balance_power";
      CPU_BOOST_ON_AC = 1;
      CPU_BOOST_ON_BAT = 1; # keep turbo for responsiveness; set 0 for max battery life
      CPU_HWP_DYN_BOOST_ON_AC = 1;
      CPU_HWP_DYN_BOOST_ON_BAT = 0;

      # ACPI platform profile
      PLATFORM_PROFILE_ON_AC = "balanced";
      PLATFORM_PROFILE_ON_BAT = "low-power";

      # PCIe / runtime PM
      PCIE_ASPM_ON_AC = "default";
      PCIE_ASPM_ON_BAT = "powersupersave";
      RUNTIME_PM_ON_AC = "on";
      RUNTIME_PM_ON_BAT = "auto";

      # Wi-Fi power saving on battery only
      WIFI_PWR_ON_AC = "off";
      WIFI_PWR_ON_BAT = "on";

      # Battery charge limit is set in the BIOS; TLP intentionally leaves it alone.
    };
  };

  boot.loader.systemd-boot.enable = true;
  # The ESP is 1 GB and linuxPackages_latest adds a kernel to it on most
  # updates; uncapped, old entries eventually fill it and switches fail.
  boot.loader.systemd-boot.configurationLimit = 10;
  # Otherwise anyone at the boot menu can edit the kernel command line, e.g.
  # init=/bin/sh for a root shell.
  boot.loader.systemd-boot.editor = false;
  # Mode 6 is this firmware's one with a readable font on the 2880x1920
  # panel. consoleMode's enum doesn't allow "6", so patch it in after the
  # builder writes loader.conf.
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
      "podman" # access to the docker-compatible socket below
      "gamemode" # GameMode's renice (see programs.gamemode)
    ];
    shell = pkgs.zsh;
    packages = with pkgs; [
      telegram-desktop
      spotify
    ];
  };

  # The repo's .zshrc sets its own prompt and runs compinit against a cached
  # dump (zsh/completion.zsh); NixOS's /etc/zshrc would otherwise do both first.
  programs.zsh = {
    enable = true;
    enableGlobalCompInit = false;
    promptInit = "";
  };

  programs.firefox.enable = true;

  # The module, not just the package: it also enables the 32-bit graphics
  # drivers and udev rules for controllers that Steam needs.
  programs.steam = {
    enable = true;
    # GNOME hands Xwayland the cursor theme and scaled size (Xcursor.theme/
    # .size), but steamwebhelper's pressure-vessel container can't see
    # /run/current-system, so without the theme in Steam's own /usr it falls
    # back to the tiny, unscalable core X cursor.
    extraPackages = [ pkgs.adwaita-icon-theme ];
  };

  # Per game: `gamescope -w 1440 -h 960 -W 2880 -H 1920 -f -r 120
  # --adaptive-sync -- %command%`. Half the panel's size scales up 2x
  # cleanly, and the iGPU can't render most 3D games at full size.
  # capSysNice stays off: gamescope's setcap wrapper fails inside Steam's
  # bubblewrap sandbox.
  programs.gamescope.enable = true;

  # Proton uses the kernel's NT sync primitives when /dev/ntsync exists, which
  # cuts CPU overhead in thread-heavy games; the module isn't autoloaded.
  boot.kernelModules = [ "ntsync" ];

  # Per game: `gamemoderun %command%`. The default igpu_desiredgov keeps the
  # CPU off the performance governor when the iGPU is the bottleneck, leaving
  # it more of the shared power budget.
  programs.gamemode = {
    enable = true;
    settings = {
      general.renice = 10;
      custom = {
        start = "${config.security.wrapperDir}/sudo -n ${lib.getExe gamingPower} on";
        end = "${config.security.wrapperDir}/sudo -n ${lib.getExe gamingPower} off";
      };
    };
  };
  security.sudo.extraRules = [
    {
      users = [ "user" ];
      commands = [
        {
          command = lib.getExe gamingPower;
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];

  nixpkgs.config.allowUnfree = true;

  # CLI/dev tools shared with the Mac live in home/common.nix. This list is
  # for system-wide tools and Linux-desktop apps.
  environment.systemPackages = with pkgs; [
    vim # root's editor, see vim-root below
    shfmt # vim-root/.vimrc's formatprg; root doesn't see the user's Home Manager packages
    wget
    dnsutils
    curl
    git # flakes need git for root's `nixos-rebuild --flake`
    htop
    mpv
    rsync
    nextcloud-client # desktop sync client; accounts/config are per-user (~/.config/Nextcloud)
    proton-vpn # Proton VPN GUI (sign in from the app)
    google-chrome # secondary browser; Firefox stays the default (see xdg.mime below)
    # Tray icons in the GNOME top bar. The startup bus scan registers an item
    # whose connection owns no SNI name (vicinae's hidden one, even with its
    # tray off) with an undefined service, which breaks the item list; later
    # registrations then get an error and Steam adds a second, legacy icon.
    # Falling back to the unique bus name keeps the list valid.
    (gnomeExtensions.appindicator.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        substituteInPlace statusNotifierWatcher.js \
          --replace-fail "?? services[0];" "?? services[0] ?? name;"
      '';
    }))
    gnomeExtensions.maximize-window-into-new-workspace # macOS-style: maximized windows get their own workspace
    # Also in home/common.nix. Listed here too because polkit only reads
    # actions from the system profile, and KeePassXC's fingerprint Quick
    # Unlock needs its org.keepassxc.KeePassXC.unlockDatabase action.
    keepassxc
  ];

  # Out-of-store like the Home Manager links, so edits apply without a rebuild.
  # Assumes the checkout at ~/dotfiles, same as home/common.nix.
  systemd.tmpfiles.rules = [
    "L+ /root/.vimrc - - - - ${config.users.users.user.home}/dotfiles/vim-root/.vimrc"
  ];

  # Needed by the AppIndicator extension for tray icons to work properly.
  services.udev.packages = [ pkgs.gnome-settings-daemon ];

  # What GNOME (e.g. Files' "Open in Terminal") launches for a terminal.
  # Ghostty itself comes from home/linux.nix.
  xdg.terminal-exec = {
    enable = true;
    settings.default = [ "com.mitchellh.ghostty.desktop" ];
  };

  # Keep Firefox as the default browser even after Chrome is installed.
  xdg.mime.defaultApplications = {
    "text/html" = "firefox.desktop";
    "x-scheme-handler/http" = "firefox.desktop";
    "x-scheme-handler/https" = "firefox.desktop";
    "x-scheme-handler/about" = "firefox.desktop";
    "x-scheme-handler/unknown" = "firefox.desktop";
  };

  # ---- Tailscale ----
  # tailscaled is a system daemon (one tailnet connection for the whole machine).
  # Making "user" the operator lets this user run `tailscale up/login/down`
  # without sudo; other non-root users can't control it.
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
    # /run/docker.sock for docker-API clients such as k3d.
    dockerSocket.enable = true;
    # Lets containers on the default network resolve each other by name (compose).
    defaultNetwork.settings.dns_enabled = true;
  };

  # ---- Read-only /etc ----
  # /etc is an overlay built from this config and mounted read-only, so only
  # Nix decides what's in it. Anything a service writes at runtime has to live
  # under /var/lib or /persist instead; the overrides below cover the writers
  # this machine has.
  system.etc.overlay = {
    enable = true;
    mutable = false;
  };
  # Keeps passwd/shadow/group in /var/lib/nixos and bind-mounts them into /etc.
  services.userborn.enable = true;
  users.mutableUsers = false;
  # Outside the repo because the repo is public.
  users.users.user.hashedPasswordFile = "/persist/secrets/user.hash";

  # resolvconf rewrites /etc/resolv.conf at runtime; resolved serves it from /run.
  services.resolved.enable = true;
  # Link-local name lookup that answers on every network; mDNS (avahi) already
  # covers .local names.
  services.resolved.settings.Resolve.LLMNR = "false";

  # Saved Wi-Fi and VPN profiles (NetworkManager's default is /etc).
  networking.networkmanager.settings.keyfile.path = "/var/lib/NetworkManager/system-connections";

  # The NixOS unit touches and chowns /etc/wpa_supplicant/imperative.conf
  # before starting, which fails on a read-only /etc and takes Wi-Fi down.
  # NetworkManager drives wpa_supplicant over D-Bus, so the file stays empty.
  systemd.services.wpa_supplicant.serviceConfig.ExecStartPre = lib.mkForce [ ];
  environment.etc."wpa_supplicant/imperative.conf".text = "";

  # ConfigurationDirectory= makes systemd mkdir under /etc before starting the
  # service, which fails here. Neither writes there: avahi would only read
  # extra service files (none configured), colord keeps its data in /var/lib.
  # avahi's comes from the NixOS module, colord's from the package's unit.
  systemd.services.avahi-daemon.serviceConfig.ConfigurationDirectory = lib.mkForce "";
  systemd.services.colord.serviceConfig.ConfigurationDirectory = "";

  # ---- Ephemeral root ----
  # / is a tmpfs, so anything written outside /nix, /home and the paths below
  # is gone after a reboot. The tmpfs and the nix, home and persist volumes
  # are declared in disko.nix.
  fileSystems =
    let
      # neededForBoot mounts these in the initrd, before any service reads
      # them: userborn needs /var/lib/nixos for stable UIDs, and systemd reads
      # /etc/machine-id at startup. A missing source fails the boot, so create
      # it under /persist before adding a path here.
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
      # Otherwise systemd makes up a new ID every boot, which splits the
      # journal per boot and changes the DHCP client ID.
      "/etc/machine-id"
      "/var/lib/nixos" # uid/gid map and the passwd/shadow files userborn writes
      "/var/lib/userborn"
      "/var/lib/systemd" # timer stamps, random seed, backlight and rfkill state
      "/var/log"
      "/var/lib/NetworkManager" # saved Wi-Fi/VPN profiles (see keyfile.path above)
      "/var/lib/bluetooth"
      "/var/lib/tailscale"
      "/var/lib/containers" # rootful podman
      "/var/lib/fprint" # fingerprint enrollments
      "/var/lib/boltd" # approved Thunderbolt devices
      "/var/lib/cups" # printers added from GNOME Settings
      "/var/lib/AccountsService" # avatar and last session
      "/var/lib/colord"
      "/var/lib/fwupd"
      "/var/lib/upower"
      "/var/lib/private" # state of DynamicUser= services
      "/var/db/sudo" # otherwise sudo lectures on the first use after every boot
    ] persist;

  # Install-time release, not the running one; don't bump it on upgrades.
  # https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion
  system.stateVersion = "26.11";
}
