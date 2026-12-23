{
  lib,
  pkgs,
  inputs,
  config,
  ...
}:
let
  system = pkgs.stdenv.hostPlatform.system;
  xoPackage = inputs.xo-nixpkg.packages.${system}.stable;
  libvhdi = inputs.xo-nixpkg.packages.${system}.libvhdi;

  generationConfig = (pkgs.formats.json { }).generate "xo-generation-config.json" {
    version = 1;
    config = {
      http = {
        publicUrl = "https://xoa.gewis.nl";
        listen = [
          {
            port = 80;
          }
          {
            port = 443;
            cert = "/var/lib/acme/xoa.gewis.nl/fullchain.pem";
            key = "/var/lib/acme/xoa.gewis.nl/key.pem";
          }
        ];
        mounts = {
          "/" = "${xoPackage}/libexec/xen-orchestra/@xen-orchestra/web/dist";
          "/v5" = "${xoPackage}/libexec/xen-orchestra/packages/xo-web/dist";
          "/v6" = "${xoPackage}/libexec/xen-orchestra/@xen-orchestra/web/dist";
        };
      };
      redis.socket = "/run/redis-xo/redis.sock";
      remoteOptions = {
        mountsDir = "/run/xo-server/mounts";
        useSudo = true;
      };
    };
  };

  xoServer = pkgs.writeShellApplication {
    name = "xo-server-start";
    runtimeInputs = [
      pkgs.cifs-utils
      pkgs.coreutils
      pkgs.git
      pkgs.lvm2
      pkgs.nfs-utils
      pkgs.ntfs3g
      pkgs.util-linux
      libvhdi
    ];
    text = ''
      export PATH="/run/wrappers/bin:$PATH"
      exec ${xoPackage}/bin/xo-server --nix-generation-config=${generationConfig}
    '';
  };
in
{
  users.groups.xo = { };
  users.groups.fuse = { };

  users.users.xo = {
    isSystemUser = true;
    group = "xo";
    home = "/var/lib/xo-server";
    shell = "${pkgs.shadow}/bin/nologin";
    extraGroups = [ "fuse" ];
  };

  sops.secrets.cloudflare-dns-api-token = {
    mode = "0400";
    restartUnits = [ "acme-order-renew-xoa.gewis.nl.service" ];
  };

  security.acme = {
    acceptTerms = true;
    defaults.email = "cbc@gewis.nl";
    certs."xoa.gewis.nl" = {
      group = "xo";
      extraDomainNames = [ "xoa.net.gewis.nl" ];
      dnsProvider = "cloudflare";
      credentialFiles = {
        CLOUDFLARE_DNS_API_TOKEN_FILE = config.sops.secrets.cloudflare-dns-api-token.path;
      };
      extraLegoFlags = [ "--dns.propagation-wait=60s" ];
      reloadServices = [ "xo-server.service" ];
    };
  };

  services.redis.servers.xo = {
    enable = true;
    user = "xo";
    group = "xo";
    port = 0;
    unixSocket = "/run/redis-xo/redis.sock";
    unixSocketPerm = 770;
  };

  systemd.tmpfiles.rules = [
    "d /var/lib/xo-server/.cache 0750 xo xo -"
    "d /var/lib/xo-server/.config 0750 xo xo -"
    "d /var/lib/xo-server/tmp 0750 xo xo -"
  ];

  systemd.services.xo-server = {
    description = "Xen Orchestra";
    wantedBy = [ "multi-user.target" ];
    wants = [
      "network-online.target"
      "acme-xoa.gewis.nl.service"
    ];
    after = [
      "network-online.target"
      "redis-xo.service"
      "acme-xoa.gewis.nl.service"
    ];
    requires = [ "redis-xo.service" ];

    environment = {
      HOME = "/var/lib/xo-server";
      NODE_ENV = "production";
      TMPDIR = "/var/lib/xo-server/tmp";
      XDG_CACHE_HOME = "/var/lib/xo-server/.cache";
      XDG_CONFIG_HOME = "/var/lib/xo-server/.config";
    };

    serviceConfig = {
      User = "xo";
      Group = "xo";
      WorkingDirectory = "${xoPackage}/libexec/xen-orchestra";
      ExecStartPre = "${pkgs.coreutils}/bin/install -d -m 0750 /run/xo-server/mounts";
      ExecStart = lib.getExe xoServer;
      StateDirectory = "xo-server";
      StateDirectoryMode = "0750";
      RuntimeDirectory = "xo-server";
      RuntimeDirectoryMode = "0750";
      Restart = "on-failure";
      RestartSec = 10;
      TimeoutStartSec = "5min";
      LimitNOFILE = "1048576";
      AmbientCapabilities = [ "CAP_NET_BIND_SERVICE" ];
      ProtectSystem = "full";
      ProtectHome = true;
      PrivateTmp = true;
      PrivateDevices = false;
      ProtectClock = true;
      ProtectHostname = true;
      ProtectKernelLogs = true;
      ProtectKernelModules = true;
      ProtectKernelTunables = true;
      ProtectControlGroups = true;
      RestrictNamespaces = true;
      RestrictRealtime = true;
    };
  };

  security.sudo.extraRules = [
    {
      users = [ "xo" ];
      commands = [
        {
          command = "${pkgs.util-linux}/bin/findmnt";
          options = [ "NOPASSWD" ];
        }
        {
          command = "${pkgs.util-linux}/bin/mount";
          options = [ "NOPASSWD" ];
        }
        {
          command = "${pkgs.util-linux}/bin/umount";
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];

  boot.kernelModules = [ "fuse" ];
  networking.firewall.allowedTCPPorts = [
    80
    443
  ];
}
