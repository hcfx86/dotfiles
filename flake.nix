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
  };

  outputs =
    {
      nixpkgs,
      nixpkgs-unstable,
      home-manager,
      disko,
      nixos-hardware,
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
          # Framework Laptop 13 Pro (Intel Core Ultra Series 3): fwupd, fprintd,
          # framework-laptop-kmod (EC/charge limit), framework-tool,
          # nvme.noacpi=1, iio sensors, Intel CPU/GPU settings.
          nixos-hardware.nixosModules.framework-intel-core-ultra-series3
          home-manager.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            # First activation on a machine that already has some of these
            # files moves them aside instead of failing.
            home-manager.backupFileExtension = "hm-backup";
            home-manager.extraSpecialArgs.pkgs-unstable = unstableFor "x86_64-linux";
            home-manager.users.ink = ./home/linux.nix;
            # At boot there's no session bus, so dconfSettings runs `dconf load`
            # under dbus-run-session; GIO then starts gvfsd on that throwaway
            # bus, and gvfsd-fuse segfaults when the bus goes away, leaving a
            # dead FUSE mount at ~/.gvfs. dconf doesn't need gvfs to write.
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
