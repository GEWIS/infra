{ config, ... }:
{
  gewis.dockPresence = {
    enable = true;

    # The docks share the printers' network behind enp1s0; the host's
    # services.dnsmasq stays the only DHCP server (networking.nix).
    manageDhcp = false;
    interface = "enp1s0";
    leaseFile = "/var/lib/dnsmasq/dnsmasq.leases";

    # Placeholder dock MACs: replace each with a real dock MAC and its seat.
    docks = {
      "02:00:00:00:00:d1" = "1";
      "02:00:00:00:00:d2" = "2";
      "02:00:00:00:00:d3" = "3";
      "02:00:00:00:00:d4" = "4";
    };

    aurora.apiKeyFile = config.sops.secrets."aurora-pc-usage-key".path;
  };

  sops.secrets."aurora-pc-usage-key" = {
    mode = "0400";
  };
}
