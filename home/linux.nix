{
  config,
  lib,
  pkgs,
  ...
}:

{
  imports = [ ./common.nix ];

  home.packages = with pkgs; [
    ghostty # the Mac gets it from a Homebrew cask (README)
    gcc # nvim-treesitter compiles parsers with cc
    gdb # nvim-dap's C and rust-gdb adapters
    wl-clipboard # totp -c
    libsecret # secret-tool: the kp* helpers' cached master password
    libnotify # notify-send from nvim/lua/plugins/ai.lua
  ];

  # Included by ghostty/.config/ghostty/config. Ghostty converts points at
  # 72 dpi on macOS but 96 dpi on GTK, so the Mac's 13pt renders ~1/3 bigger
  # here; 10pt matches it physically with workstation at 2x and the M2 Air at its
  # default scaled resolution (both ~130 logical px per inch).
  xdg.configFile."ghostty-linux/config".text = ''
    font-size = 10
  '';

  # Only useful because hosts/workstation/configuration.nix makes user the Tailscale
  # operator; the icon shows up through the AppIndicator GNOME extension.
  services.tailscale-systray.enable = true;

  # Makes the Nerd Font from home.packages visible to fontconfig.
  fonts.fontconfig.enable = true;

  # Spotlight-style launcher, opened by the Super+Space binding below.
  programs.vicinae = {
    enable = true;
    systemd.enable = true;
    # Settings set here still win, but the settings GUI (favorites, extension
    # toggles) can save its own changes instead of hitting a read-only file.
    mutableSettings = true;
    settings = {
      theme = {
        dark.name = "rose-pine";
        light.name = "rose-pine";
      };
      close_on_focus_loss = true;
      pop_to_root_on_close = true;
      # The AppIndicator extension's startup bus scan registers the icon a
      # second time if it runs before vicinae claims its tray bus name, and no
      # startup delay reliably avoids that.
      tray.enabled = false;
    };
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
      # Otherwise near-screen-sized new windows get maximized on open, and the
      # maximize-to-new-workspace extension below whisks them off the current one.
      "org/gnome/mutter".auto-maximize = false;
      "org/gnome/settings-daemon/plugins/color" = {
        night-light-enabled = false;
        night-light-schedule-automatic = false;
      };
      "org/gnome/shell" = {
        favorite-apps = [
          "firefox.desktop"
          "org.gnome.Nautilus.desktop"
          "com.mitchellh.ghostty.desktop"
          "org.keepassxc.KeePassXC.desktop"
          "spotify.desktop"
          "org.telegram.desktop.desktop"
          "steam.desktop"
        ];
        # The extensions themselves are installed in hosts/workstation/configuration.nix.
        enabled-extensions = [
          "appindicatorsupport@rgcjonas.gmail.com"
          "MaximizeWindowIntoNewWorkspace@kyleross.com"
        ];
      };
      # macOS-style keys: Super+Space for the launcher above, Super+Up for the
      # overview as Mission Control. GNOME's defaults hold both keys: input-source
      # switching (useless with the single xkb layout in
      # hosts/workstation/configuration.nix) and maximize (Alt+F10 still toggles it).
      "org/gnome/desktop/wm/keybindings" = {
        switch-input-source = lib.hm.gvariant.mkEmptyArray lib.hm.gvariant.type.string;
        maximize = lib.hm.gvariant.mkEmptyArray lib.hm.gvariant.type.string;
      };
      "org/gnome/shell/keybindings".toggle-overview = [ "<Super>Up" ];
      # A GNOME custom shortcut rather than Vicinae's global_shortcuts, so GNOME
      # owns the key and it shows up in Settings > Keyboard like the others.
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
