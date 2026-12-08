{ config, lib, inputs, ... }:

# ユーザー設定 (Home Manager を NixOS モジュールとして使う)。
#
# リポジトリの config/ home/ share/ を、ホームの同じ場所から作業コピーの
# 実ファイルへリンクする (mkOutOfStoreSymlink)。ライスを書き換えると
# 再構築なしでそのまま反映され、変更は git の差分として残る。
# 何をリンクするかはリポジトリの中身から決まるので、ディレクトリを足して
# 再構築すればリンクも増える。
#
#   config/<名前>/           -> ~/.config/<名前>
#     (environment.d と fontconfig はファイルごと)
#   home/<ファイル>          -> ~/<ファイル> (リンクとして追跡しているものは同じリンク)
#   share/<名前>/            -> ~/.local/share/<名前>
#   share/{icons,quickshell,themes}/<名前>/ -> ~/.local/share/.../<名前>
#   state/<ファイル>         -> ~/.local/state/<ファイル> (無いときだけコピー)
#   seed/<ファイル>          -> ~/<ファイル> (無いときだけコピー。アプリ自身が書き換える
#                               設定の初期値: Claude Code や Codex の設定など。
#                               中の @HOME@ はホームのパスに置き換わる)
#   machines/<ホスト名>/config/<ファイル> -> ~/.config/<ファイル> (機体ごと)
let
  user = config.my.user.name;
  repo = config.my.dotfiles.path;
  hostName = config.networking.hostName;
  osStateVersion = config.system.stateVersion;

  # フレークが見ているリポジトリの写し。一覧を作るためだけに読む。
  src = ../..;

  entries = dir: if builtins.pathExists dir then builtins.readDir dir else { };
  dirsIn = dir: lib.attrNames (lib.filterAttrs (_: type: type == "directory") (entries dir));
  filesIn = dir:
    if builtins.pathExists dir then
      map (f: lib.removePrefix "${toString dir}/" (toString f)) (lib.filesystem.listFilesRecursive dir)
    else [ ];

  # Home Manager 自身もファイルを置くディレクトリは、丸ごとではなく
  # ファイルごとにリンクする。
  sharedConfigDirs = [ "environment.d" "fontconfig" "systemd" ];
  allConfigDirs = dirsIn (src + "/config");
  configDirs = lib.filter (d: !lib.elem d sharedConfigDirs) allConfigDirs;
  configFiles = lib.concatMap
    (d: map (f: "${d}/${f}") (filesIn (src + "/config/${d}")))
    (lib.filter (d: lib.elem d sharedConfigDirs) allConfigDirs);

  # ~/.local/share のうち、ほかのアプリと共有するディレクトリは中身ごとに、
  # それ以外は丸ごとリンクする。
  sharedParents = [ "icons" "quickshell" "themes" ];
  shareDirs = lib.concatMap
    (d: if lib.elem d sharedParents then map (c: "${d}/${c}") (dirsIn (src + "/share/${d}")) else [ d ])
    (dirsIn (src + "/share"));

  # home/ の中身。リンクとして追跡しているもの (例: starship.toml ->
  # touhou-theme/current/starship.toml) は、作業コピーへリンクすると相対
  # パスが作業コピーの中で解決されてしまうので、同じリンクをホームに作る。
  walk = dir: rel:
    lib.concatLists (lib.mapAttrsToList
      (name: type:
        let path = if rel == "" then name else "${rel}/${name}"; in
        if type == "directory" then walk (dir + "/${name}") path else [ { inherit path type; } ])
      (entries dir));
  homeEntries = walk (src + "/home") "";
  homeFiles = map (e: e.path) (lib.filter (e: e.type != "symlink") homeEntries);
  homeLinks = map (e: e.path) (lib.filter (e: e.type == "symlink") homeEntries);
  stateFiles = filesIn (src + "/state");
  seedFiles = filesIn (src + "/seed");

  # 機体ごとのファイル (モニター配置など)。リンク済みの config/<名前>/ の
  # 中に置くものは作業コピー側に、それ以外は ~/.config に直接リンクする。
  hostFiles = filesIn (src + "/machines/${hostName}/config");
  insideConfigDir = f: lib.elem (lib.head (lib.splitString "/" f)) configDirs;
  hostFilesInRepo = lib.filter insideConfigDir hostFiles;
  hostFilesInHome = lib.filter (f: !insideConfigDir f) hostFiles;

  # コンポジターの設定が無条件に読む機体ごとのファイル。保存したものが
  # 無い機体では、セッションが起動できるよう空のファイルを作る。
  placeholders = lib.optional (lib.elem "hypr" configDirs) "hypr/monitors.lua";

  up = f: lib.concatStringsSep "/" (map (_: "..") (lib.splitString "/" f));
in
{
  imports = [ inputs.home-manager.nixosModules.home-manager ];

  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  # リンク先に既にあるファイルやディレクトリは消さず、<名前>.pre-hm に退避する。
  home-manager.backupFileExtension = "pre-hm";

  home-manager.users.${user} = { config, lib, ... }:
    let
      link = path: config.lib.file.mkOutOfStoreSymlink "${repo}/${path}";
    in
    {
      home.stateVersion = osStateVersion;
      # Home Manager の説明書は入れない (設定はすべてこのファイルにある)。
      manual.manpages.enable = false;

      xdg.configFile =
        lib.genAttrs (configDirs ++ configFiles) (p: { source = link "config/${p}"; })
        // lib.genAttrs hostFilesInHome (f: { source = link "machines/${hostName}/config/${f}"; });

      xdg.dataFile = lib.genAttrs shareDirs (d: { source = link "share/${d}"; });

      home.file = lib.genAttrs homeFiles (f: { source = link "home/${f}"; });

      home.activation.dotfilesSeed = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        seed() { # <元> <先>: 無いときだけ、@HOME@ をホームに置き換えてコピーする
          [ -e "$2" ] && return 0
          [[ -v DRY_RUN ]] && { echo "would seed $2"; return 0; }
          mkdir -p "$(dirname "$2")"
          sed "s|@HOME@|$HOME|g" "$1" > "$2"
        }
        ${lib.concatMapStrings (f: ''
          seed ${lib.escapeShellArg "${src + "/state"}/${f}"} "''${XDG_STATE_HOME:-$HOME/.local/state}"/${lib.escapeShellArg f}
        '') stateFiles}
        ${lib.concatMapStrings (f: ''
          seed ${lib.escapeShellArg "${src + "/seed"}/${f}"} "$HOME"/${lib.escapeShellArg f}
        '') seedFiles}
        ${lib.concatMapStrings (f: ''
          # home/ でリンクとして追跡しているもの: 同じリンクをホームに作る。
          want="$(readlink ${lib.escapeShellArg "${src + "/home"}/${f}"})"
          dst="$HOME"/${lib.escapeShellArg f}
          if [ "$(readlink "$dst" 2>/dev/null)" != "$want" ] && [[ ! -v DRY_RUN ]]; then
            if [ -e "$dst" ] || [ -L "$dst" ]; then mv -f "$dst" "$dst.pre-hm"; fi
            mkdir -p "$(dirname "$dst")"
            ln -s "$want" "$dst"
          fi
        '') homeLinks}
        repo=${lib.escapeShellArg repo}
        # 使用中の壁紙へのリンクは実行時の状態なので ~/.local/state に置く
        # (以前は追跡している config/hypr/<シェル>/ の中にあった)。以前の場所の
        # リンクが実在する画像を指していれば、最初の 1 回だけ引き継ぐ。
        for shell in capsule meridian; do
          old="$repo/config/hypr/$shell/current-wallpaper"
          new="''${XDG_STATE_HOME:-$HOME/.local/state}/hyprland-$shell/current-wallpaper"
          if [ ! -L "$new" ] && [ -L "$old" ] && [ -e "$old" ] && [[ ! -v DRY_RUN ]]; then
            mkdir -p "$(dirname "$new")"
            ln -s "$(readlink "$old")" "$new"
          fi
        done
        if [ -d "$repo/config" ] && [[ ! -v DRY_RUN ]]; then
          ${lib.concatMapStrings (f: ''
            # 機体ごとのファイル: 作業コピーの config/ から machines/ へリンクする。
            if [ ! -e "$repo/config/"${lib.escapeShellArg f} ] && [ ! -L "$repo/config/"${lib.escapeShellArg f} ]; then
              ln -s ${lib.escapeShellArg "${up f}/machines/${hostName}/config/${f}"} "$repo/config/"${lib.escapeShellArg f}
            fi
          '') hostFilesInRepo}
          ${lib.concatMapStrings (f: ''
            [ -e "$repo/config/"${lib.escapeShellArg f} ] || : > "$repo/config/"${lib.escapeShellArg f}
          '') placeholders}
        fi
      '';
    };
}
