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

  # Included by ghostty/.config/ghostty/config. Ghostty uses 72 dpi on macOS
  # but 96 on GTK, so 10pt here matches the Mac's 13pt physically.
  xdg.configFile."ghostty-linux/config".text = ''
    font-size = 10
  '';

  # Needs user to be the Tailscale operator (hosts/workstation/configuration.nix).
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
        # Installed in hosts/workstation/configuration.nix.
        enabled-extensions = [
          "appindicatorsupport@rgcjonas.gmail.com"
          "MaximizeWindowIntoNewWorkspace@kyleross.com"
        ];
      };
      # Frees Super+Space (launcher) and Super+Up (overview) for macOS-style
      # use. There's only one xkb layout, and Alt+F10 still maximizes.
      "org/gnome/desktop/wm/keybindings" = {
        switch-input-source = lib.hm.gvariant.mkEmptyArray lib.hm.gvariant.type.string;
        maximize = lib.hm.gvariant.mkEmptyArray lib.hm.gvariant.type.string;
        close = [ "<Super>q" "<Alt>F4" ];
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
