# The empty machine the handover test starts from: a minimal NixOS as it is
# right after installation (UEFI, one disk, one user), built from the
# nixpkgs revision pinned in nixos/flake.lock.
#
# Added for the harness only: sshd and the harness's public key.
{ authorizedKey, user ? "tester" }:
let
  lock = builtins.fromJSON (builtins.readFile ../../nixos/flake.lock);
  nixpkgs = builtins.fetchTree lock.nodes.nixpkgs.locked;
  pkgs = import nixpkgs { system = "x86_64-linux"; config = { }; overlays = [ ]; };
  inherit (pkgs) lib;

  machine = { config, modulesPath, ... }: {
    imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];

    boot.loader.systemd-boot.enable = true;
    boot.loader.efi.canTouchEfiVariables = false;
    boot.growPartition = true;
    fileSystems."/" = {
      device = "/dev/disk/by-label/nixos";
      fsType = "ext4";
      autoResize = true;
    };
    fileSystems."/boot" = {
      device = "/dev/disk/by-label/ESP";
      fsType = "vfat";
      options = [ "fmask=0077" "dmask=0077" ];
    };

    # The installer's default host name.
    networking.hostName = "nixos";

    users.users.${user} = {
      isNormalUser = true;
      extraGroups = [ "wheel" "networkmanager" ];
      initialPassword = "e2e-dummy-password";
      openssh.authorizedKeys.keys = [ authorizedKey ];
    };
    users.users.root.openssh.authorizedKeys.keys = [ authorizedKey ];
    # The harness cannot type a sudo password.
    security.sudo.wheelNeedsPassword = false;
    services.openssh.enable = true;

    documentation.enable = false;
    system.stateVersion = config.system.nixos.release;
  };

  eval = import "${nixpkgs}/nixos/lib/eval-config.nix" {
    system = "x86_64-linux";
    modules = [ machine ];
  };
in
{
  image = import "${nixpkgs}/nixos/lib/make-disk-image.nix" {
    inherit pkgs lib;
    inherit (eval) config;
    partitionTableType = "efi";
    format = "qcow2";
    diskSize = "auto";
    additionalSpace = "1024M";
    # What nixos-generate-config leaves behind; setup.sh reads the state
    # version from it.
    configFile = pkgs.writeText "configuration.nix" ''
      { config, pkgs, ... }:
      {
        imports = [ ./hardware-configuration.nix ];
        boot.loader.systemd-boot.enable = true;
        boot.loader.efi.canTouchEfiVariables = true;
        users.users.${user} = { isNormalUser = true; extraGroups = [ "wheel" "networkmanager" ]; };
        system.stateVersion = "${eval.config.system.nixos.release}";
      }
    '';
  };

  tools = pkgs.buildEnv {
    name = "e2e-tools";
    paths = [ pkgs.qemu_kvm pkgs.socat pkgs.age pkgs.sops pkgs.openssh pkgs.jq ];
  };
  ovmf = pkgs.OVMF.fd;
}
