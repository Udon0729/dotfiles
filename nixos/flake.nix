{
  description = "Minimal NixOS Plasma configuration";

  inputs = {
    nixpkgs.url =
      "github:NixOS/nixpkgs/241313f4e8e508cb9b13278c2b0fa25b9ca27163";
    
    codexPkgs.url = "github:NixOS/nixpkgs/master";

    # Noctalia v5.0.0: reviewed upstream commit, pinned for reproducibility.
    noctalia = {
      url =
        "github:noctalia-dev/noctalia/7ddcd1dfdd4455192d597e77683ad0c69ac6fd98";
    };
  };

  outputs = { nixpkgs, codexPkgs, noctalia, ... }: {
    nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit codexPkgs noctalia; };

      modules = [
        ./configuration.nix
      ];
    };
  };
}
