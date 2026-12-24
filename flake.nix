{
  description = "GEWIS CBC infrastructure";

  nixConfig = {
    extra-substituters = [ "https://xen-orchestra-ce.cachix.org" ];
    extra-trusted-public-keys = [
      "xen-orchestra-ce.cachix.org-1:WAOajkFLXWTaFiwMbLidlGa5kWB7Icu29eJnYbeMG7E="
    ];
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    aurora-audio-player = {
      url = "github:GEWIS/aurora-audio-player";
      flake = false;
    };

    aurora-lights-proxy = {
      url = "github:GEWIS/aurora-lights-proxy";
      flake = false;
    };

    comin = {
      url = "github:nlewo/comin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    geprint.url = "github:GEWIS/GEPRINT";

    impermanence.url = "github:nix-community/impermanence";

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    xo-nixpkg.url = "github:closure-labs/xo-nixpkg";
  };

  outputs =
    inputs@{
      nixpkgs,
      comin,
      disko,
      geprint,
      impermanence,
      sops-nix,
      ...
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
      pkgsFor = system: nixpkgs.legacyPackages.${system};
      inherit (nixpkgs) lib;
      sopsConfig = import ./nix/sops-config.nix { inherit lib; };
      sopsFor = system: sopsConfig.outputsFor (pkgsFor system);

      host =
        name: extraModules:
        nixpkgs.lib.nixosSystem {
          specialArgs = { inherit inputs; };
          modules = [
            { nixpkgs.hostPlatform = "x86_64-linux"; }
            comin.nixosModules.comin
            disko.nixosModules.disko
            impermanence.nixosModules.impermanence
            sops-nix.nixosModules.sops
            ./nix/modules
            ./nix/hosts/${name}
          ]
          ++ extraModules;
        };
    in
    {
      nixosConfigurations = {
        s3-01 = host "s3-01" [ ];

        xo-01 = host "xo-01" [ ];

        pcgewisa = host "pcgewisa" [ ];

        pcgewisb = host "pcgewisb" [ ];

        pcgewisc = host "pcgewisc" [ ];

        pcgewisd = host "pcgewisd" [ ];

        pcgewisinfo = host "pcgewisinfo" [
          geprint.nixosModules.default
        ];
      };

      packages = forAllSystems (system: {
        sops-config = (sopsFor system).package;
        docs = import ./nix/packages/docs.nix { pkgs = pkgsFor system; };
      });

      apps = forAllSystems (system: {
        sops-config = (sopsFor system).app;
      });

      checks = forAllSystems (system: {
        sops-config = (sopsFor system).check;
        service-pc = import ./nix/tests/service-pc.nix {
          pkgs = pkgsFor system;
          inherit inputs;
        };
      });

      devShells = forAllSystems (
        system:
        let
          pkgs = pkgsFor system;
        in
        {
          default = import ./nix/devshell.nix { inherit pkgs; };
        }
      );

      formatter = forAllSystems (system: (pkgsFor system).nixfmt);
    };
}
