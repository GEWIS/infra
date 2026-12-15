{ ... }:
{
  imports = [
    ./admin.nix
    ./comin.nix
    ./common.nix
    ./dock-presence.nix
    ./motd.nix
    ./netbird.nix
    ./nvidia.nix
    ./persistence.nix
    ./service-pc
    ./shell.nix
    ./ssh-user-ca.nix
    ./tmpfs-root.nix
    ./zabbix-agent.nix
  ];
}
