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

    # Wayluse (Wayland のウィンドウをエージェントから操作する CLI)。nixpkgs に無い
    # ので配布元の flake から取る (modules/agent-tools.nix)。
    wayluse = {
      url = "github:nakasyou/wayluse";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # 秘密(SSH鍵・APIキーなど)を age で暗号化して nixos/secrets/ に置き、
    # 有効化のときに復号して配置する (modules/secrets.nix)。
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # ユーザー設定: ~/.config などをこのリポジトリへリンクする (modules/home.nix)。
    # nixpkgs の固定と同じ時期のコミット。
    home-manager = {
      url =
        "github:nix-community/home-manager/39411a8e12a5526d992e65bc7e3dc9a4414d6713";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs@{ nixpkgs, ... }:
    let
      # hosts/<名前>/ がそのままホストになる (_template はひな形)。
      hosts = builtins.filter (name: name != "_template")
        (builtins.attrNames (nixpkgs.lib.filterAttrs (_: type: type == "directory")
          (builtins.readDir ./hosts)));

      mkHost = name: nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = {
          inherit inputs;
          inherit (inputs) codexPkgs;
        };
        modules = [ ./modules/secrets.nix ./hosts/${name} ];
      };
    in
    {
      nixosConfigurations = nixpkgs.lib.genAttrs hosts mkHost;
    };
}
