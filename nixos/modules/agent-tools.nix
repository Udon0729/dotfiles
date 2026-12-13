{ config, lib, pkgs, inputs, ... }:

# コマンドラインの開発ツールのうち、nixpkgs の固定版では古くなるもの。
# 以前は最初の機体で NixOS の構成の外に手で入れていた。
#
# claude / codex / opencode / wrangler / cf は、配布元の最新版をホームに取得する
# スクリプトが ~/.local/bin にある (リポジトリの home/.local/bin/)。新しい機体
# では最初に実行したときに本体が入る。ここでは、そのスクリプトが使う道具と、
# 取得した実行ファイルが動くためのローダーを、変わらないパスに用意する:
#
#   /etc/static/agent-launchers/bin    curl, jq, patchelf など (スクリプトが PATH の先頭に置く)
#   /etc/static/agent-launchers/musl   claude (linux-x64-musl) のローダー
#   /etc/static/agent-launchers/glibc  opencode / codex-voice-host のローダーとライブラリ
#
# /etc/agent-launchers ではなく /etc/static/agent-launchers を参照するのは、
# Orca のような buildFHSEnv サンドボックス内でも /etc/static は見えるため。
# 取得した実行ファイルにはこのパスを書き込む (/nix/store のパスは書かない)
# ので、システムを更新して古い musl や glibc が回収されても動き続ける。
let
  launcherTools = pkgs.buildEnv {
    name = "agent-launcher-tools";
    paths = with pkgs; [
      bash
      coreutils
      curl
      gnugrep
      gnused
      gnutar
      gzip
      jq
      patchelf
      python3
      util-linux # flock
    ];
    pathsToLink = [ "/bin" ];
  };

  wayluse = inputs.wayluse.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  environment.etc."agent-launchers/bin".source = "${launcherTools}/bin";
  environment.etc."agent-launchers/musl".source = pkgs.musl;
  environment.etc."agent-launchers/glibc".source = pkgs.glibc;

  # Wayluse: Wayland のウィンドウをエージェントから操作する CLI と常駐デーモン。
  # 以前は `nix profile install` と手書きのユーザーユニットで入れていた。
  # 版は flake.lock の wayluse 入力 (`nix flake update wayluse` で上げる)。
  environment.systemPackages = [ wayluse ];

  # NixOS のユニット生成 (systemd.user.services) は PATH を最小限に固定する。
  # デーモンはアプリを起動するので、セッションの環境をそのまま使えるよう
  # ユニットの本文を直接書く。
  systemd.user.units."wayluse.service" = {
    wantedBy = [ "graphical-session.target" ];
    text = ''
      [Unit]
      Description=Wayluse session daemon
      Documentation=https://github.com/nakasyou/wayluse
      After=graphical-session-pre.target
      PartOf=graphical-session.target

      [Service]
      Type=simple
      ExecStart=${lib.getExe wayluse} daemon -q
      Restart=on-failure
      RestartSec=1s
    '';
  };

  # Wayluse の使い方を Claude Code に教えるスキル。CLI と同じコミットのものを
  # ~/.claude/skills/wayluse にリンクする。手で置いたディレクトリが既にある
  # 場合は触らない (消せば次の有効化でリンクになる)。
  home-manager.users.${config.my.user.name} = { lib, ... }: {
    home.activation.wayluseSkill = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      dst="$HOME/.claude/skills/wayluse"
      if { [ -L "$dst" ] || [ ! -e "$dst" ]; } && [[ ! -v DRY_RUN ]]; then
        mkdir -p "$(dirname "$dst")"
        ln -sfn ${inputs.wayluse}/skills/wayluse "$dst"
      fi
    '';
  };
}
