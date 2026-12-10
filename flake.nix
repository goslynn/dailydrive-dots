{
  description = "vgonz — KDE Plasma on NixOS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Declarative KDE Plasma config for home-manager. See nix/home/plasma/.
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
  };

  outputs =
    {
      nixpkgs,
      home-manager,
      plasma-manager,
      ...
    }@inputs:
    {
      nixosConfigurations.laptop = nixpkgs.lib.nixosSystem {
        # No `system` argument on purpose. It is a legacy alias for
        # nixpkgs.hostPlatform, which hardware-configuration.nix already sets —
        # and defining both trips the nixpkgs assertion against mixing the
        # platform options with the legacy ones.
        specialArgs = { inherit inputs; };

        modules = [
          ./nix/hosts/laptop
          ./nix/system/desktop.nix
          ./nix/system/services.nix
          ./nix/system/networking.nix
          ./nix/system/packages.nix
          ./nix/system/gaming.nix
          ./nix/system/virtualisation.nix

          home-manager.nixosModules.home-manager
          {
            home-manager = {
              useGlobalPkgs = true;
              useUserPackages = true;
              users.vgonz = import ./nix/home;

              sharedModules = [ plasma-manager.homeModules.plasma-manager ];

              # First switch runs against a home that already has files in it.
              # Move them aside instead of aborting the whole activation.
              backupFileExtension = "hm-bak";

              # An existing .hm-bak would otherwise abort the activation,
              # leaving the session without its dotfiles.
              overwriteBackup = true;
            };
          }
        ];
      };
    };
}
