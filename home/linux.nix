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
    };
  };

  # Starting with the session races the AppIndicator extension's startup bus
  # scan, which registers the tray icon a second time under the unique bus name.
  systemd.user.services.vicinae.Service.ExecStartPre = "${pkgs.coreutils}/bin/sleep 3";

  # macOS-style keys: Super+Space for the launcher above, Super+Up for the
  # overview as Mission Control. GNOME's defaults hold both keys: input-source
  # switching (useless with the single xkb layout in
  # hosts/workstation/configuration.nix) and maximize (Alt+F10 still toggles it).
  dconf.settings = {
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
