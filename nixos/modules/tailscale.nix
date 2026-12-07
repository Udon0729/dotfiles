{ lib, pkgs, inputs, ... }:

{
  # 全ホスト共通: tailnet に参加し、Tailscale SSH で入れるようにする。
  # 初回のみ各ホストで `sudo tailscale up` によるログインが必要。
  services.tailscale.enable = true;

  # Tailscale だけ新しい nixpkgs から取る (1.106.4)。本体 nixpkgs の固定はそのまま。
  services.tailscale.package =
    inputs.tailscalePkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system}.tailscale;

  # Tailscale SSH: tailnet内の端末から鍵なしでSSHできる(認証・認可はTailscaleのACL)。
  # sshd(services.openssh)は起動しない。Mac側は `ssh <ホスト名>`。
  # mkAfter: ホスト側が足すフラグ(exit nodeなど)の後ろに置く。
  services.tailscale.extraSetFlags = lib.mkAfter [ "--ssh" ];
  networking.firewall.trustedInterfaces = [ "tailscale0" ];
  networking.firewall.allowedUDPPorts = [ 41641 ];
}
