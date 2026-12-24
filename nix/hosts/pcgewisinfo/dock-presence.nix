{ config, ... }:
{
  gewis.dockPresence = {
    enable = true;

    # The docks share the printers' network behind enp1s0; the host's
    # services.dnsmasq stays the only DHCP server (networking.nix).
    manageDhcp = false;
    interface = "enp1s0";
    leaseFile = "/var/lib/dnsmasq/dnsmasq.leases";

    docks = {
      "80:6d:97:93:06:e0" = "1";
      "80:6d:97:93:07:ef" = "2";
      "80:6d:97:93:0a:5d" = "3";
      "80:6d:97:93:08:6c" = "4";
      "80:6d:97:93:06:ec" = "5";
      "80:6d:97:93:0a:5c" = "6";
    };

    aurora.apiKeyFile = config.sops.secrets."aurora-pc-usage-key".path;
  };

  sops.secrets."aurora-pc-usage-key" = {
    mode = "0400";
  };
}
