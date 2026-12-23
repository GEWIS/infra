{ lib, ... }:
{
  imports = [
    ../../modules/xcpng.nix
    ./disko.nix
    ./xen-orchestra.nix
  ];

  networking.hostName = "xo-01";
  networking.firewall.allowedTCPPorts = [ 22 ];
  systemd.network.networks."10-lan".dhcpV4Config.ClientIdentifier = "mac";
  system.stateVersion = "26.05";

  nix.settings.auto-optimise-store = true;

  users.users.root.openssh.authorizedKeys.keys = [
    (lib.fileContents ./break-glass.pub)
  ];

  gewis.sshUserCa.enable = true;

  gewis.netbird = {
    enable = true;
    dnsLabel = "xo";
  };

  sops = {
    age.keyFile = "/var/lib/sops-nix/key.txt";
    defaultSopsFile = ../../../secrets/xo-01.yaml;
  };
}
