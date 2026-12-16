{ pkgs, ... }:

{
  imports = [ ./common.nix ];

  home.username = "inaki.dominguez";
  home.homeDirectory = "/Users/inaki.dominguez";

  home.packages = with pkgs; [
    bashInteractive # scripts/hcf/aws-assume needs bash 5+; macOS ships 3.2
  ];

  # Standalone install: provides the `home-manager` command itself.
  programs.home-manager.enable = true;
}
