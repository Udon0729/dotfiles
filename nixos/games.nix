{ pkgs, ... }:

{
  # 東方などの旧作Windowsゲーム用の共通基盤。
  # 起動は ~/.local/bin/touhou が担当し、ここでは実行環境だけを提供する。

  # 32bit/64bit両対応のWine(wow64)。
  environment.systemPackages = [
    pkgs.wineWow64Packages.stable
    # exeからアイコンを取り出してメニュー項目を作るため(touhou --add)
    pkgs.icoutils
  ];

  # 640x480などの固定解像度ゲームを整数倍で拡大するためのネスト型コンポジター。
  programs.gamescope.enable = true;

  # 旧作はGDIで「ＭＳ ゴシック」を指定して文字を描く。寸法互換のIPAフォントで置換し、
  # 文字の大きさと字形を原作に合わせる(置換設定は ~/.local/bin/touhou が行う)。
  fonts.packages = [ pkgs.ipafont ];

  # Direct3D 8/9/10/11 -> Vulkan 変換DLL(Windows用)をランチャーから参照する。
  environment.etc."dxvk".source = pkgs.dxvk.bin;
}
