{ ... }:

{
  # Ryzen 3 4300U: favor desktop responsiveness during local Nix builds.
  # max-jobs and cores multiply; the previous auto/0 could request 4 x 4.
  # Builders may ignore cores, so lower scheduling priority as well.
  nix.settings = {
    max-jobs = 1;
    cores = 3;
  };
  nix.daemonIOSchedPriority = 7;

  systemd.services.nix-daemon.serviceConfig = {
    Nice = 10;
    CPUWeight = 25;
    IOWeight = 25;
  };

  # Allocate compressed storage on demand before falling back to SATA swap.
  # 25% is the logical capacity (~3.6 GiB), not reserved physical memory.
  # Keep the existing disk swap and the kernel's swappiness unchanged.
  zramSwap = {
    enable = true;
    algorithm = "lz4";
    memoryPercent = 25;
    priority = 100;
  };
}
