{
  config,
  lib,
  pkgs,
  identifiers,
  ...
}:

let
  # Keep the Windows build in its own prefix so Wine never mixes its registry
  # and config with other Windows applications.
  pob2Prefix = "${config.home.homeDirectory}/.local/share/wine-prefixes/pob2";
  pob2 = pkgs.writeShellApplication {
    name = "pob2";
    runtimeInputs = [
      pkgs.findutils
      pkgs.wineWow64Packages.stable
    ];
    text = ''
      export WINEPREFIX="${pob2Prefix}"
      exe="$WINEPREFIX/drive_c/users/${identifiers.userName}/AppData/Roaming/Path of Building Community (PoE2)/Path of Building-PoE2.exe"
      if [[ ! -f "$exe" ]]; then
        exe=$(find "$WINEPREFIX/drive_c/users" -type f -name 'Path*Building*PoE2*.exe' -print -quit 2>/dev/null || true)
      fi
      if [[ -z "$exe" || ! -f "$exe" ]]; then
        echo "Path of Building 2 is not installed in $WINEPREFIX." >&2
        exit 1
      fi
      exec wine "$exe" "$@"
    '';
  };
in
{
  imports = [
    ./common.nix
    ./opencode.nix
  ];

  home.packages = with pkgs; [
    ghostty # the Mac gets it from a Homebrew cask (README)
    gcc # nvim-treesitter compiles parsers with cc
    gdb # nvim-dap's C and rust-gdb adapters
    wl-clipboard # totp -c
    libsecret # secret-tool: the kp* helpers' cached master password
    libnotify # notify-send from nvim/lua/plugins/ai.lua
    talosctl # the Talos cluster
    wineWow64Packages.stable # PoB is a 64-bit executable
    pob2 # launcher around the dedicated Wine prefix
  ];

  xdg.desktopEntries.path-of-building-poe2 = {
    name = "Path of Building 2";
    comment = "Path of Exile 2 build planner";
    exec = "${pob2}/bin/pob2";
    terminal = false;
    categories = [
      "Game"
      "Utility"
    ];
    icon = "applications-games";
  };

  # Included by ghostty/.config/ghostty/config. Ghostty uses 72 dpi on macOS
  # but 96 on GTK, so 10pt here matches the Mac's 13pt physically.
  xdg.configFile."ghostty-linux/config".text = ''
    font-size = 10
  '';

  # Display monitor serials come from local/identifiers.nix, not the public repo.
  home.file.".config/desk-layout/serials".text = ''
    BIG_SERIAL=${identifiers.monitors.big}
    SIDE_SERIAL=${identifiers.monitors.side}
  '';

  # Needs the user to be the Tailscale operator (hosts/workstation/configuration.nix).
  services.tailscale-systray.enable = true;

  fonts.fontconfig.enable = true;

  programs.vicinae = {
    enable = true;
    systemd.enable = true;
    # Settings here still win; the GUI can save the rest (favorites, extensions).
    mutableSettings = true;
    settings = {
      theme = {
        dark.name = "rose-pine";
        light.name = "rose-pine";
      };
      close_on_focus_loss = true;
      pop_to_root_on_close = true;
      # AppIndicator's startup scan registers the icon twice if it runs before
      # vicinae claims its tray bus name, and no startup delay avoids that.
      tray.enabled = false;
    };
  };

  # GNOME saves layouts by connector name, and the eGPU's daisy chain gets new
  # ones on every replug, so the desk layout is reapplied by monitor serial.
  systemd.user.services.desk-layout = {
    Unit = {
      Description = "Restore the desk monitor layout";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = lib.getExe (
        pkgs.writeShellApplication {
          name = "desk-layout";
          runtimeInputs = with pkgs; [
            mutter # gdctl
            glib # gdbus
            gawk
            gnugrep
          ];
          text = ''
            applied=

            serials=$HOME/.config/desk-layout/serials
            [ -r "$serials" ] || return 0
            # shellcheck disable=SC1090
            . "$serials"

            apply() {
              local monitors big side
              # "SERIAL CONNECTOR" per monitor; mutter may be mid-change.
              monitors=$(gdctl show | awk '/──Monitor /{c=$2} /Serial: /{print $NF, c}') || return 0
              big=$(awk -v s="$BIG_SERIAL" '$1 == s {print $2}' <<<"$monitors")
              side=$(awk -v s="$SIDE_SERIAL" '$1 == s {print $2}' <<<"$monitors")
              if [ -z "$big" ] || [ -z "$side" ]; then return 0; fi
              # Once per set of connectors: our own change fires MonitorsChanged
              # too, and a rearrangement in Settings lasts until the next replug.
              if [ "$monitors" = "$applied" ]; then return 0; fi

              local args=(
                -L -M "$side" --mode 1920x1080@60.000 --transform 90 --x 0 --y 0
                -L -M "$big" --mode 2560x1440@120.000 --primary --x 1080 --y 283
              )
              # With the eGPU (the removable card, same test as egpu-outputs in
              # hosts/workstation/configuration.nix) the laptop panel stays off: its
              # scale 2 makes Xwayland report every monitor at double size,
              # which breaks fullscreen in games. Absent with the lid closed.
              if ! grep -qsx removable /sys/class/drm/card*/device/removable &&
                grep -q ' eDP-1$' <<<"$monitors"; then
                args+=(-L -M eDP-1 --mode 2880x1920@120.000 --scale 2 --x 3640 --y 470)
              fi
              if gdctl set "''${args[@]}"; then applied=$monitors; fi
            }

            apply
            while read -r line; do
              case $line in *MonitorsChanged*) apply ;; esac
            done < <(gdbus monitor --session --dest org.gnome.Mutter.DisplayConfig \
              --object-path /org/gnome/Mutter/DisplayConfig)
          '';
        }
      );
      Restart = "always";
      RestartSec = 2;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  # Keys declared here are reset on every switch; anything else stays editable
  # in GNOME Settings. `dconf watch /` shows the key behind a GUI toggle.
  dconf.settings =
    let
      wallpaper = {
        picture-uri = "file://${./wallpapers/building.jpg}";
        picture-options = "zoom";
      };
    in
    {
      "org/gnome/desktop/interface" = {
        color-scheme = "prefer-dark";
        accent-color = "purple";
        show-battery-percentage = true;
      };
      "org/gnome/desktop/peripherals/touchpad" = {
        tap-to-click = true;
        two-finger-scrolling-enabled = true;
      };
      "org/gnome/desktop/peripherals/mouse" = {
        accel-profile = "flat";
        speed = -0.205128;
      };
      "org/gnome/desktop/background" = wallpaper // {
        picture-uri-dark = wallpaper.picture-uri;
      };
      "org/gnome/desktop/screensaver" = wallpaper // {
        lock-delay = lib.hm.gvariant.mkUint32 1800;
      };
      "org/gnome/desktop/session".idle-delay = lib.hm.gvariant.mkUint32 0;
      # Do Not Disturb: notifications still land in the clock's message list.
      "org/gnome/desktop/notifications".show-banners = false;
      "org/gnome/settings-daemon/plugins/power" = {
        sleep-inactive-ac-type = "nothing";
        sleep-inactive-battery-type = "nothing";
        ambient-enabled = false;
        power-button-action = "interactive";
      };
      # Otherwise large new windows open maximized, and the
      # maximize-to-new-workspace extension moves them off the current one.
      "org/gnome/mutter".auto-maximize = false;
      "org/gnome/settings-daemon/plugins/color" = {
        night-light-enabled = true;
        night-light-schedule-automatic = false;
        night-light-schedule-from = 22.0;
        night-light-schedule-to = 7.0;
        night-light-temperature = lib.hm.gvariant.mkUint32 4201;
      };
      "org/gnome/shell" = {
        # Otherwise hidden while the user is the only user account.
        always-show-log-out = true;
        favorite-apps = [
          "firefox.desktop"
          "org.gnome.Nautilus.desktop"
          "com.mitchellh.ghostty.desktop"
          "org.keepassxc.KeePassXC.desktop"
          "spotify.desktop"
          "org.telegram.desktop.desktop"
          "steam.desktop"
        ];
        # Installed in hosts/workstation/configuration.nix.
        enabled-extensions = [
          "appindicatorsupport@rgcjonas.gmail.com"
          "MaximizeWindowIntoNewWorkspace@kyleross.com"
        ];
      };
      # Otherwise Alt+Tab only cycles windows on the current workspace.
      "org/gnome/shell/window-switcher".current-workspace-only = false;
      # Frees Super+Space (launcher) and Super+Up (overview) for macOS-style
      # use. There's only one xkb layout, and no monitor sits above another.
      "org/gnome/desktop/wm/keybindings" = {
        switch-input-source = lib.hm.gvariant.mkEmptyArray lib.hm.gvariant.type.string;
        move-to-monitor-up = lib.hm.gvariant.mkEmptyArray lib.hm.gvariant.type.string;
        # Alt+Tab cycles individual windows instead of grouped per app.
        switch-windows = [
          "<Alt>Tab"
          "<Super>Tab"
        ];
        switch-windows-backward = [
          "<Alt><Shift>Tab"
          "<Super><Shift>Tab"
        ];
        switch-applications = lib.hm.gvariant.mkEmptyArray lib.hm.gvariant.type.string;
        switch-applications-backward = lib.hm.gvariant.mkEmptyArray lib.hm.gvariant.type.string;
        maximize = [ "<Super><Shift>Up" ];
        close = [
          "<Super>q"
          "<Alt>F4"
        ];
      };
      "org/gnome/shell/keybindings".toggle-overview = [ "<Super>Up" ];
      # A GNOME shortcut rather than Vicinae's global_shortcuts, so it shows up
      # in Settings > Keyboard.
      "org/gnome/settings-daemon/plugins/media-keys".custom-keybindings = [
        "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/vicinae/"
      ];
      "org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/vicinae" = {
        name = "Vicinae";
        command = "${lib.getExe' config.programs.vicinae.package "vicinae"} toggle";
        binding = "<Super>space";
      };
    };
}
