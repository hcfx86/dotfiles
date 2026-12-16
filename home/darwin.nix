{ config, pkgs, ... }:

{
  imports = [ ./common.nix ];

  home.username = "inaki.dominguez";
  home.homeDirectory = "/Users/inaki.dominguez";

  home.packages = with pkgs; [
    bashInteractive # scripts/hcf/aws-assume needs bash 5+; macOS ships 3.2
  ];

  # Standalone install: provides the `home-manager` command itself.
  programs.home-manager.enable = true;

  # Weekly, same 30-day window as lv426's nix.gc (hosts/lv426/configuration.nix).
  # Not Home Manager's nix.gc: on macOS it hands its `options` string to
  # launchd as a single argument, which nix-collect-garbage rejects.
  launchd.agents.nix-gc = {
    enable = true;
    config = {
      ProgramArguments = [
        "${pkgs.nix}/bin/nix-collect-garbage"
        "--delete-older-than"
        "30d"
      ];
      StartCalendarInterval = [
        {
          Weekday = 0;
          Hour = 12;
          Minute = 0;
        }
      ];
      StandardOutPath = "${config.home.homeDirectory}/Library/Logs/nix-gc.log";
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/nix-gc.log";
    };
  };
}
