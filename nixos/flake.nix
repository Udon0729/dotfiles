{
  description = "NixOS desktop configuration (multi-host)";

  inputs = {
    nixpkgs.url =
      "github:NixOS/nixpkgs/241313f4e8e508cb9b13278c2b0fa25b9ca27163";
    
    codexPkgs.url = "github:NixOS/nixpkgs/master";

    # Tailscale だけ新しい nixpkgs から取る (modules/remote-desktop.nix)。
    tailscalePkgs.url =
      "github:NixOS/nixpkgs/09a32ca73feeb148758995f6617770490bb7b48a";

    # Orca (stablyai/orca) packaged as a flake: github.com/Udon0729/nixos-orca
    nixos-orca = {
      url = "github:Udon0729/nixos-orca";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # 秘密(SSH鍵・APIキーなど)を age で暗号化して nixos/secrets/ に置き、
    # 有効化のときに復号して配置する (modules/secrets.nix)。
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Noctalia v5.0.0: reviewed upstream commit, pinned for reproducibility.
    noctalia = {
      url =
        "github:noctalia-dev/noctalia/7ddcd1dfdd4455192d597e77683ad0c69ac6fd98";
    };
  };

  outputs = inputs@{ nixpkgs, ... }:
    let
      # hosts/<名前>/default.nix を持つホストの一覧。追加したらここに足す。
      hosts = [ "nixos" ];

      mkHost = name: nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = {
          inherit inputs;
          inherit (inputs) codexPkgs noctalia;
        };
        modules = [ ./modules/secrets.nix ./hosts/${name} ];
      };
    in
    {
      nixosConfigurations = nixpkgs.lib.genAttrs hosts mkHost;
    };
}
