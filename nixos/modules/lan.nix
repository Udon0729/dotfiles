{ lib, ... }:

{
  options.my.lanSubnet = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    example = "192.168.11.0/24";
    description = ''
      このホストが置かれる信頼できる自宅LANのCIDR。指定すると、LAN向けに公開する
      サービス(VNC、Sunshine、DNSなど)のファイアウォール規則がこの範囲に限って開く。
      nullならLANには開けず、Tailscale経由だけになる。
    '';
  };
}
