{
  description = "Euro-Office Nextcloud connector — Nix package";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      # Build the package:  nix build github:yourname/eurooffice-nextcloud-nix
      packages = forAllSystems (system:
        let pkgs = nixpkgs.legacyPackages.${system};
        in {
          default          = pkgs.callPackage ./eurooffice-nextcloud.nix {};
          eurooffice-nextcloud = pkgs.callPackage ./eurooffice-nextcloud.nix {};
        }
      );

      # Use as an overlay in your NixOS config or flake
      overlays.default = final: prev: {
        eurooffice-nextcloud = final.callPackage ./eurooffice-nextcloud.nix {};
      };
    };
}
