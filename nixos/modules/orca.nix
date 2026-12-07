{ config, lib, inputs, ... }:

{
  imports = [ inputs.nixos-orca.nixosModules.default ];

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
    environment.PATH = lib.mkForce
      "${config.my.user.home}/.local/bin:/run/wrappers/bin:/etc/profiles/per-user/${config.my.user.name}/bin:/nix/var/nix/profiles/default/bin:/run/current-system/sw/bin";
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
