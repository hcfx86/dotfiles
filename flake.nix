{
  description = "ink's dotfiles: lv426 (NixOS) and the work Mac (Home Manager)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    # Only for packages the release lags too far behind on (see home/common.nix).
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Declares lv426's partitions and LVM volumes (hosts/lv426/disko.nix).
    disko = {
      url = "github:nix-community/disko/v1.13.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware";
      # Its own nixpkgs is only for its CI checks; the modules use ours.
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # The coding agent on lv426 (home/hermes.nix). Pinned to a release. It
    # keeps its own nixpkgs (unstable), which its Python lock is built
    # against; home-manager is only for its checks.
    hermes-agent = {
      url = "github:NousResearch/hermes-agent/v1.1.0";
      inputs.home-manager.follows = "home-manager";
    };
  };

  outputs =
    {
      nixpkgs,
      nixpkgs-unstable,
      home-manager,
      disko,
      nixos-hardware,
      hermes-agent,
      ...
    }:
    let
      unstableFor =
        system:
        import nixpkgs-unstable {
          inherit system;
          config.allowUnfree = true;
        };
    in
    {
      nixosConfigurations.lv426 = nixpkgs.lib.nixosSystem {
        modules = [
          ./hosts/lv426/configuration.nix
          disko.nixosModules.disko
          # Framework Laptop 13 Pro (Intel Core Ultra Series 3)
          nixos-hardware.nixosModules.framework-intel-core-ultra-series3
          home-manager.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            # Moves existing files aside instead of failing activation.
            home-manager.backupFileExtension = "hm-backup";
            home-manager.extraSpecialArgs.pkgs-unstable = unstableFor "x86_64-linux";
            home-manager.extraSpecialArgs.hermes-agent = hermes-agent;
            home-manager.users.ink = ./home/linux.nix;
            # At boot dconf runs under dbus-run-session; GIO starts gvfsd on
            # that throwaway bus, and gvfsd-fuse segfaults when it goes away,
            # leaving a dead FUSE mount at ~/.gvfs. dconf doesn't need gvfs.
            systemd.services.home-manager-ink.environment.GIO_USE_VFS = "local";
          }
        ];
      };

      homeConfigurations."inaki.dominguez" = home-manager.lib.homeManagerConfiguration {
        pkgs = import nixpkgs {
          system = "aarch64-darwin";
          config.allowUnfree = true;
        };
        extraSpecialArgs.pkgs-unstable = unstableFor "aarch64-darwin";
        modules = [ ./home/darwin.nix ];
      };
    };
}
