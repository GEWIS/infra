{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.gewis.dockPresence;

  stateDir = "/var/lib/dock-presence";
  managedLeaseFile = "${stateDir}/dnsmasq.leases";
  macRegex = "([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}";
  reportUrl = lib.escapeShellArg "${lib.removeSuffix "/" cfg.aurora.url}/api/handler/screen/info/pc-usage";

  # One "<lowercase mac> <pcId>" line per dock, read by the lease hook and the reporter.
  docksFile = pkgs.writeText "dock-presence-docks" (
    lib.concatStrings (lib.mapAttrsToList (mac: pcId: "${lib.toLower mac} ${pcId}\n") cfg.docks)
  );

  onLease = pkgs.writeShellApplication {
    name = "dock-presence-on-lease";
    runtimeInputs = [
      pkgs.gawk
      pkgs.coreutils
      pkgs.util-linux
      config.systemd.package
    ];
    text = ''
      action="$1" mac="$2" ip="$3" host="''${4:-*}"
      dock="$(awk -v mac="$mac" '$1 == mac { print $2 }' ${docksFile})"
      logger -t dock-presence-lease "$action $mac $ip $host dock=''${dock:-unknown}"
      # Give the client time to configure its address before the ARP probe.
      sleep 2
      systemctl start --no-block dock-presence-report.service
    '';
  };

  dnsmasqConf = pkgs.writeText "dock-presence-dnsmasq.conf" ''
    interface=${cfg.interface}
    bind-interfaces
    port=0
    pid-file=/run/dock-presence-dhcp.pid
    log-dhcp
    dhcp-authoritative
    dhcp-range=${cfg.dhcpRange.start},${cfg.dhcpRange.end},${cfg.leaseTime}
    dhcp-option=3
    dhcp-option=6
    dhcp-leasefile=${cfg.leaseFile}
    dhcp-script=${lib.getExe onLease}
    script-on-renewal
  '';

  report = pkgs.writeShellApplication {
    name = "dock-presence-report";
    runtimeInputs = with pkgs; [
      coreutils
      gawk
      iputils
      jq
      curl
    ];
    text = ''
      now="$(date +%s)"
      entries=()
      logs=()
      while read -r mac pcId; do
        lease="$(awk -v mac="$mac" -v now="$now" \
          '$2 == mac && $1 > now && $1 > best { best = $1; line = $3 " " $4 } END { print line }' \
          ${cfg.leaseFile} || true)"
        occupied=no
        if [ -n "$lease" ]; then
          read -r ip host <<< "$lease"
          if arping -q -c 3 -w 3 -I ${cfg.interface} "$ip"; then
            occupied=yes
          fi
        fi
        if [ "$occupied" = yes ]; then
          if [ "$host" = "*" ]; then name=docked; else name="$host"; fi
          entries+=("$(jq -nc --arg pcId "$pcId" --arg name "$name" '{pcId: $pcId, memberId: null, name: $name}')")
          logs+=("dock $pcId ($mac): occupied by $host at $ip")
        else
          entries+=("$(jq -nc --arg pcId "$pcId" '{pcId: $pcId}')")
          logs+=("dock $pcId ($mac): free")
        fi
      done < ${docksFile}

      payload="$(printf '%s\n' "''${entries[@]}" | jq -sc '{pcs: .}')"
      last=/run/dock-presence-report/last-payload.json
      if [ "$payload" != "$(cat "$last" 2>/dev/null || true)" ]; then
        printf '%s\n' "''${logs[@]}"
        printf '%s\n' "$payload" > "$last"
      fi

      # Always POST: aurora shows a seat offline after 5 minutes without a report.
      curl --fail-with-body --silent --show-error --max-time 10 \
        -H "X-API-Key: $(cat "$CREDENTIALS_DIRECTORY/api-key")" \
        -H 'Content-Type: application/json' \
        --data "$payload" \
        ${reportUrl}
    '';
  };
in
{
  options.gewis.dockPresence = {
    enable = lib.mkEnableOption "dock presence detection";

    interface = lib.mkOption {
      type = lib.types.str;
      example = "enp3s0";
      description = ''
        Adapter wired to the isolated dock switch. The module owns it:
        NetworkManager leaves it alone, and the DHCP unit gives it {option}`address`.
      '';
    };

    address = lib.mkOption {
      type = lib.types.str;
      default = "10.99.0.1";
      description = "Static address of {option}`interface`.";
    };

    prefixLength = lib.mkOption {
      type = lib.types.ints.between 8 30;
      default = 24;
      description = "Prefix length of {option}`address`.";
    };

    dhcpRange = lib.mkOption {
      type = lib.types.submodule {
        options = {
          start = lib.mkOption {
            type = lib.types.str;
            default = "10.99.0.50";
            description = "First address handed out.";
          };
          end = lib.mkOption {
            type = lib.types.str;
            default = "10.99.0.250";
            description = "Last address handed out.";
          };
        };
      };
      default = { };
      description = ''
        Addresses handed out to docked laptops. The server never sends a
        default gateway or DNS server, so the dock's uplink keeps using its own
        route.
      '';
    };

    leaseTime = lib.mkOption {
      type = lib.types.str;
      default = "10m";
      description = ''
        DHCP lease time. Kept short so a lease from a laptop that has left does
        not linger.
      '';
    };

    interval = lib.mkOption {
      type = lib.types.ints.positive;
      default = 30;
      description = ''
        Seconds between presence checks and reports to aurora. Must stay well
        under aurora's 5-minute staleness window.
      '';
    };

    manageDhcp = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Run the module's own dnsmasq instance on {option}`interface`. With false
        the host's services.dnsmasq stays the only DHCP server: the module
        attaches its lease hook to that server and reads {option}`leaseFile`.
      '';
    };

    leaseFile = lib.mkOption {
      type = lib.types.str;
      default = managedLeaseFile;
      example = "/var/lib/dnsmasq/dnsmasq.leases";
      description = ''
        Lease file the reporter reads. With manageDhcp false this must be the
        lease file of the host's services.dnsmasq; the module writes it into
        that server's settings, so server and reporter cannot drift apart.
      '';
    };

    docks = lib.mkOption {
      type = lib.types.attrsOf (lib.types.strMatching "([1-9]|10)");
      default = { };
      example = {
        "00:11:22:aa:bb:cc" = "3";
      };
      description = ''
        Maps each dock MAC to an aurora seat id. aurora's PC map only knows the
        seats "1" to "10", and a seat must not also be reported by
        `Send-PcUsage.ps1`, or the two sources overwrite each other.
      '';
    };

    aurora = lib.mkOption {
      type = lib.types.submodule {
        options = {
          url = lib.mkOption {
            type = lib.types.str;
            default = "https://aurora.gewis.nl";
            description = "Base URL of the aurora core.";
          };
          apiKeyFile = lib.mkOption {
            type = lib.types.str;
            description = ''
              Runtime path to an integration key with the `setInfoPcUsage`
              scope. It is a string, not a Nix path, so the key never lands in
              the store.
            '';
          };
        };
      };
      default = { };
      description = "Where and how to report seat occupancy.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.docks != { };
        message = "gewis.dockPresence.docks is empty: map at least one dock MAC to an aurora seat.";
      }
      {
        assertion = lib.all (mac: builtins.match macRegex mac != null) (lib.attrNames cfg.docks);
        message = "gewis.dockPresence.docks: every key must be a MAC address like 00:11:22:aa:bb:cc.";
      }
      {
        assertion = lib.allUnique (lib.attrValues cfg.docks);
        message = "gewis.dockPresence.docks: two docks map to the same aurora seat.";
      }
      {
        assertion = cfg.manageDhcp || config.services.dnsmasq.enable;
        message = "gewis.dockPresence.manageDhcp = false requires services.dnsmasq.enable = true on this host.";
      }
    ];

    networking.networkmanager.unmanaged = lib.mkIf (cfg.manageDhcp && config.networking.networkmanager.enable) [
      "interface-name:${cfg.interface}"
    ];

    networking.firewall.interfaces.${cfg.interface}.allowedUDPPorts = lib.mkIf cfg.manageDhcp [ 67 ];

    users.users.dock-presence = lib.mkIf cfg.manageDhcp {
      isSystemUser = true;
      group = "dock-presence";
    };
    users.groups.dock-presence = lib.mkIf cfg.manageDhcp { };

    systemd.services.dock-presence-dhcp = lib.mkIf cfg.manageDhcp {
      description = "DHCP server for the dock presence network";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];
      path = [
        pkgs.iproute2
        pkgs.dnsmasq
      ];
      preStart = ''
        ip link set dev ${cfg.interface} up
        ip address replace ${cfg.address}/${toString cfg.prefixLength} dev ${cfg.interface}
        touch ${cfg.leaseFile}
        chown -R dock-presence ${stateDir}
        dnsmasq --test -C ${dnsmasqConf}
      '';
      serviceConfig = {
        ExecStart = "${pkgs.dnsmasq}/bin/dnsmasq -k --user=dock-presence -C ${dnsmasqConf}";
        StateDirectory = "dock-presence";
        StateDirectoryMode = "0755";
        PrivateTmp = true;
        ProtectSystem = true;
        ProtectHome = true;
        Restart = "on-failure";
        RestartSec = "10s";
      };
    };

    # Shared mode: attach the lease hook and pin the lease file on the host's
    # existing DHCP server.
    services.dnsmasq.settings = lib.mkIf (!cfg.manageDhcp) {
      dhcp-leasefile = cfg.leaseFile;
      dhcp-script = lib.getExe onLease;
      script-on-renewal = true;
    };

    systemd.services.dock-presence-report = {
      description = "Report docked laptops to aurora";
      after = lib.optional cfg.manageDhcp "dock-presence-dhcp.service";
      serviceConfig = {
        Type = "oneshot";
        ExecStart = lib.getExe report;
        LoadCredential = "api-key:${cfg.aurora.apiKeyFile}";
        RuntimeDirectory = "dock-presence-report";
        RuntimeDirectoryPreserve = "yes";
      };
    };

    systemd.timers.dock-presence-report = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnActiveSec = "${toString cfg.interval}s";
        OnUnitActiveSec = "${toString cfg.interval}s";
        AccuracySec = "1s";
      };
    };
  };
}
