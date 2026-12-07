{
  description = "Minimal NixOS Plasma configuration";

  inputs = {
    nixpkgs.url =
      "github:NixOS/nixpkgs/241313f4e8e508cb9b13278c2b0fa25b9ca27163";
    
    codexPkgs.url = "github:NixOS/nixpkgs/master";

    # Tailscale だけ新しい nixpkgs から取る (1.106.4)。本体 nixpkgs の固定はそのまま。
    tailscalePkgs.url =
      "github:NixOS/nixpkgs/09a32ca73feeb148758995f6617770490bb7b48a";

    # Orca (stablyai/orca) packaged as a flake: github.com/Udon0729/nixos-orca
    nixos-orca = {
      url = "github:Udon0729/nixos-orca";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Noctalia v5.0.0: reviewed upstream commit, pinned for reproducibility.
    noctalia = {
      url =
        "github:noctalia-dev/noctalia/7ddcd1dfdd4455192d597e77683ad0c69ac6fd98";
    };
  };

  outputs = { nixpkgs, codexPkgs, tailscalePkgs, noctalia, nixos-orca, ... }: {
    nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit codexPkgs noctalia; };

      modules = [
        ./configuration.nix
        nixos-orca.nixosModules.default
        {
          services.tailscale.package =
            tailscalePkgs.legacyPackages.x86_64-linux.tailscale;

          programs.orca.enable = true;
          # Orca desktop app as the always-on hub: started with the graphical session,
          # it reaches the compute servers over SSH and the phone pairs with it.
          # (The headless orca-server cannot manage SSH hosts in Orca 1.4.272.)
          systemd.user.services.orca-desktop = {
            description = "Orca desktop app (always-on hub)";
            wantedBy = [ "graphical-session.target" ];
            partOf = [ "graphical-session.target" ];
            after = [ "graphical-session.target" ];
            # Give the app the same PATH as a login session (gh, ssh, git, agent CLIs).
            # Without this, systemd user units only get coreutils/findutils/grep/sed.
            environment.PATH = nixpkgs.lib.mkForce
              "/home/munaoka/.local/bin:/run/wrappers/bin:/etc/profiles/per-user/munaoka/bin:/nix/var/nix/profiles/default/bin:/run/current-system/sw/bin";
            # Orca runs inside an FHS sandbox whose /etc/ssl/certs is empty; point TLS clients
            # (e.g. the Antigravity ACP server) at the host CA bundle, reachable via /etc/static.
            environment.SSL_CERT_FILE = "/etc/static/ssl/certs/ca-certificates.crt";
            environment.NIX_SSL_CERT_FILE = "/etc/static/ssl/certs/ca-certificates.crt";
            environment.REQUESTS_CA_BUNDLE = "/etc/static/ssl/certs/ca-certificates.crt";
            serviceConfig = {
              ExecStart = "/run/current-system/sw/bin/orca-ide-desktop --password-store=gnome-libsecret";
              Restart = "on-failure";
              RestartSec = 10;
            };
          };
        }
      ];
    };
  };
}
