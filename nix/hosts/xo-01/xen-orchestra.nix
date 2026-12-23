{
  lib,
  pkgs,
  inputs,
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
            cert = "/var/lib/xo-server/tls/cert.pem";
            key = "/var/lib/xo-server/tls/key.pem";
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
      pkgs.openssl
      pkgs.util-linux
      libvhdi
    ];
    text = ''
      install -d -m 0700 /var/lib/xo-server/tls
      if [ ! -s /var/lib/xo-server/tls/cert.pem ] || [ ! -s /var/lib/xo-server/tls/key.pem ]; then
        ${pkgs.openssl}/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 825 \
          -subj "/CN=xoa.gewis.nl" \
          -addext "subjectAltName=DNS:xoa.gewis.nl,DNS:xoa.net.gewis.nl" \
          -keyout /var/lib/xo-server/tls/key.pem \
          -out /var/lib/xo-server/tls/cert.pem
        chmod 0600 /var/lib/xo-server/tls/key.pem
      fi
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
    wants = [ "network-online.target" ];
    after = [
      "network-online.target"
      "redis-xo.service"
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
  networking.firewall.allowedTCPPorts = [ 80 443 ];
}
