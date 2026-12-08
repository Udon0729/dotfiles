{ config, pkgs, lib, ... }:

let
  # このホストの tailnet 上の名前とアドレス、および自宅LAN。
  tailnet = "taile5f4c7.ts.net";
  tailnetFqdn = "${config.networking.hostName}.${tailnet}";
  tailscaleIp = "100.110.250.125"; # `tailscale ip -4`
  lan = config.my.lanSubnet;

  monitorScript = pkgs.writeScriptBin "homeserver-monitor" ''
    #!${pkgs.python3}/bin/python3
    ${builtins.readFile ./homeserver-monitor.py}
  '';

  dashboardRoot = pkgs.runCommand "homeserver-dashboard" { } ''
    mkdir -p $out
    cp ${./homeserver-dashboard.html} $out/index.html
  '';
in
{
  # ---------------------------------------------------------------------------
  # 1. 常時稼働に向けた足回り（自動 GC・最適化・サスペンド抑止）
  # ---------------------------------------------------------------------------

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  nix.optimise = {
    automatic = true;
    dates = [ "weekly" ];
  };

  # 常時稼働サーバーとして意図しないスリープ・休止を防ぐ（画面消灯 DPMS は維持）。
  systemd.targets = {
    sleep.enable = false;
    suspend.enable = false;
    hibernate.enable = false;
    hybrid-sleep.enable = false;
  };

  # ---------------------------------------------------------------------------
  # 2. 監視・通知（ntfy / Uptime Kuma / 計算サーバー read-only SSH 監視 + Dashboard）
  # ---------------------------------------------------------------------------

  # 自前プッシュ通知サーバー。tailscale0 と localhost からのみ到達可能（firewall は開けない）。
  # iOS アプリでバックグラウンド通知を受けるため upstream-base-url に ntfy.sh を設定する。
  services.ntfy-sh = {
    enable = true;
    settings = {
      base-url = "https://${tailnetFqdn}:8443";
      listen-http = ":2586";
      behind-proxy = true;
      upstream-base-url = "https://ntfy.sh";
    };
  };

  # 汎用死活監視 UI（HTTP/TCP/Ping 監視、通知先に http://127.0.0.1:2586 の ntfy を指定可能）。
  services.uptime-kuma = {
    enable = true;
    settings = {
      HOST = "0.0.0.0";
      PORT = "3001";
    };
  };

  # 監視スクリプトの状態置き場（munaoka が書き出し、caddy が読み取る）。
  systemd.tmpfiles.rules = [
    "d /var/lib/homeserver-monitor 0755 ${config.my.user.name} users -"
  ];

  # リモート計算サーバー（freccia/thalys/lyria/kanolab）は変更せず read-only SSH で 5 分おきに監視。
  systemd.user.services.homeserver-monitor = {
    description = "Collect NixOS and remote lab server health metrics";
    path = with pkgs; [
      openssh
      systemd
      python3
    ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${monitorScript}/bin/homeserver-monitor";
    };
  };

  systemd.user.timers.homeserver-monitor = {
    description = "Run homeserver-monitor every 5 minutes";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "1m";
      OnUnitActiveSec = "5m";
      Persistent = true;
    };
  };

  # 統合ダッシュボード（Tailscale/localhost のポート 80 のみ。443 は将来の tailscale serve 用に空ける）。
  services.caddy = {
    enable = true;
    globalConfig = ''
      auto_https off
    '';
    virtualHosts."http://:80".extraConfig = ''
      handle /status.json {
        root * /var/lib/homeserver-monitor
        file_server
        header Cache-Control "no-store"
      }
      handle {
        root * ${dashboardRoot}
        file_server
      }
    '';
  };

  # ---------------------------------------------------------------------------
  # 3. Tailscale Exit Node & AdGuard Home（LAN / Tailscale 向け自前 DNS）
  # ---------------------------------------------------------------------------

  # Tailscale Exit Node 用ルーティング設定。
  # tailscale.nix の extraSetFlags = [ "--ssh" ] とマージされる。
  # 最終有効化は Tailscale 管理画面で nixos の Exit Node 承認が必要。
  services.tailscale = {
    useRoutingFeatures = "server";
    extraSetFlags = [
      "--advertise-exit-node"
      "--accept-dns=false"
    ];
  };

  # --accept-dns=false でも nixos 自身から MagicDNS 名を引けるようにする。
  networking.hosts.${tailscaleIp} = [ tailnetFqdn ];

  # 自前 DNS + 広告・トラッカー遮断。
  # 管理 UI (:3000) は tailscale0 / localhost のみ。DNS (:53) は tailscale0 と自宅 LAN に公開する。
  services.adguardhome = {
    enable = true;
    openFirewall = false;
    mutableSettings = true;
    host = "0.0.0.0";
    port = 3000;
    settings = {
      dns = {
        bind_hosts = [ "0.0.0.0" ];
        port = 53;
        upstream_dns = [
          "https://dns.cloudflare.com/dns-query"
          "https://dns.quad9.net/dns-query"
          "[/${tailnet}/]100.100.100.100"
        ];
        bootstrap_dns = [
          "1.1.1.1"
          "9.9.9.9"
        ];
        enable_dnssec = true;
      };
      filtering = {
        protection_enabled = true;
        filtering_enabled = true;
      };
      filters = [
        {
          enabled = true;
          url = "https://adguardteam.github.io/HostlistsRegistry/assets/filter_1.txt";
          name = "AdGuard DNS filter";
          id = 1;
        }
        {
          enabled = true;
          url = "https://adguardteam.github.io/HostlistsRegistry/assets/filter_2.txt";
          name = "AdAway Default Blocklist";
          id = 2;
        }
      ];
    };
  };

  # 自宅 LAN (my.lanSubnet) からの DNS (53/tcp, 53/udp) を許可する。
  # Tailscale 側 (tailscale0) は tailscale.nix で trustedInterfaces 済み。
  networking.firewall.extraCommands = lib.mkIf (lan != null) ''
    iptables -A nixos-fw -p udp -s ${lan} --dport 53 -j nixos-fw-accept
    iptables -A nixos-fw -p tcp -s ${lan} --dport 53 -j nixos-fw-accept
  '';
}
