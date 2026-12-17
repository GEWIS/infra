let
  lights = "lights";
in
{
  systemd.network.links."10-${lights}" = {
    matchConfig.PermanentMACAddress = "ac:15:a2:02:de:16";
    linkConfig.Name = lights;
  };

  # GNOME turns NetworkManager on; left managed, it would put its DHCP
  # profile on the controller port instead of the static address below.
  networking.networkmanager.unmanaged = [ "interface-name:${lights}" ];

  networking.interfaces.${lights} = {
    useDHCP = false;
    ipv4.addresses = [
      {
        address = "169.254.0.1";
        prefixLength = 16;
      }
    ];
  };
}
