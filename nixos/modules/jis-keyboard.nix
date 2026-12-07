{ config, lib, pkgs, ... }:

let
  ids = config.my.jisKeyboardIds;
in
{
  options.my.jisKeyboardIds = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    example = [ "0b39:0001:e4fc7fc2" ];
    description = ''
      JIS配列として扱うキーボードのkeyd ID。`sudo keyd monitor` で確認できる。
      空ならkeydを有効にしない(US配列のキーボードだけの機体)。
    '';
  };

  # システム全体はUS配列を基準にし、ここに挙げたJISキーボードだけkeydで変換する。
  config = lib.mkIf (ids != [ ]) {
    services.keyd = {
      enable = true;

      keyboards.jis = {
        inherit ids;

        settings.global.default_layout = "jp";

        extraConfig = ''
          ${builtins.readFile "${pkgs.keyd}/share/keyd/layouts/jp"}

          [jp]
          # JISの半角/全角キーでfcitx5を切り替える。
          grave = C-space

          # JIS固有の「ろ」「￥」キーをUS基準の出力へ変換する。
          ro = \
          yen = \

          [jp_shift]
          ro = _
          yen = |
        '';
      };
    };
  };
}
