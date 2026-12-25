{
  config,
  pkgs,
  identifiers,
  ...
}:

{
  imports = [ ./common.nix ];

  home.username = identifiers.macUserName;
  home.homeDirectory = "/Users/${identifiers.macUserName}";

  home.packages = with pkgs; [
    bashInteractive # scripts/infra/aws-assume needs bash 5+; macOS ships 3.2
  ];

  # Standalone install: provides the `home-manager` command itself.
  programs.home-manager.enable = true;

  # Weekly, same 30-day window as the workstation's nix.gc
  # (hosts/workstation/configuration.nix).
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
