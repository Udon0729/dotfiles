{ lib, pkgs, ... }:

# Orca の Computer Use（Linux）用の設定。
# Orca は PATH 上の python3 で AT-SPI 経由の画面操作スクリプトを動かすため、
# システムの python3 に PyGObject を足し、AT-SPI と GTK3 の typelib を
# GI_TYPELIB_PATH に追加したラッパーで置き換える。Python 本体の版は pkgs.python3 のまま。
let
  pythonWithGi = pkgs.python3.withPackages (ps: [ ps.pygobject3 ]);

  giTypelibPath = lib.makeSearchPath "lib/girepository-1.0" (with pkgs; [
    at-spi2-core
    gtk3
    gdk-pixbuf
    pango.out
    harfbuzz.out
    atk
    glib.out
    gobject-introspection
    cairo
  ]);

  python3ComputerUse = pkgs.runCommand "python3-computer-use" {
    nativeBuildInputs = [ pkgs.makeWrapper ];
  } ''
    mkdir -p $out/bin
    for name in python3 python; do
      makeWrapper ${pythonWithGi}/bin/python3 $out/bin/$name \
        --prefix GI_TYPELIB_PATH : ${giTypelibPath}
    done
  '';
in
{
  # ilyamiro-shell.nix の素の python3 と bin/python3 が重なるので、こちらを優先させる。
  environment.systemPackages = [ (lib.hiPrio python3ComputerUse) ];

  # AT-SPI のバスとレジストリ。Plasma でも有効だが、Niri/Hyprland 単体でも動くよう明示する。
  services.gnome.at-spi2-core.enable = true;
}
