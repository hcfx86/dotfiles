{ pkgs, link, ... }:

{
  imports = [ ./common.nix ];

  home.packages = with pkgs; [
    ghostty # the Mac gets it from a Homebrew cask (README)
    gcc # nvim-treesitter compiles parsers with cc
    gdb # nvim-dap's C and rust-gdb adapters
    wl-clipboard # totp -c
    xclip # totp -c outside a Wayland session
    libsecret # secret-tool: the kp* helpers' cached master password
    libnotify # notify-send from nvim/lua/plugins/ai.lua
  ];

  # Only useful because hosts/workstation/configuration.nix makes user the Tailscale
  # operator; the icon shows up through the AppIndicator GNOME extension.
  services.tailscale-systray.enable = true;

  # Makes the Nerd Font from home.packages visible to fontconfig.
  fonts.fontconfig.enable = true;
  xdg.configFile."fontconfig/fonts.conf".source = link "fontconfig/.config/fontconfig/fonts.conf";
}
