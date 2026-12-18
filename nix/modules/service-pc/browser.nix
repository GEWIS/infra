{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (import ./lib.nix { inherit config lib pkgs; })
    cfg
    browserWmClass
    browserUnit
    needsKiosk
    sessionUnit
    ;

  browserUrl =
    browser:
    if browser.url != null then lib.escapeShellArg browser.url else ''"$(cat ${browser.urlFile})"'';

  curlSeconds = 5;
  pollSeconds = 2;

  # Runs as ExecStartPre, so the placement helpers in ExecStartPost only start
  # looking for the window once Firefox is actually being launched.
  urlWaiter =
    name: browser:
    pkgs.writeShellScript "service-pc-wait-${name}" ''
      set -eu
      url=${browserUrl browser}
      deadline=$(( $(date +%s) + ${toString browser.waitTimeout} ))
      until ${lib.getExe pkgs.curl} -sSf --max-time ${toString curlSeconds} -o /dev/null "$url"; do
        if [ ${toString browser.waitTimeout} -gt 0 ] && [ "$(date +%s)" -ge "$deadline" ]; then
          echo "service-pc-browser-${name}: $url did not answer within ${toString browser.waitTimeout}s; starting anyway" >&2
          break
        fi
        sleep ${toString pollSeconds}
      done
    '';

  # `--new-instance` keeps Firefox from handing the URL to an already running
  # instance and exiting, which would put the unit in a restart loop.
  # Firefox resolves `--profile` with realpath, so the directory has to exist
  # before it starts.
  browserLauncher =
    name: browser:
    pkgs.writeShellScript "service-pc-browser-${name}" ''
      set -eu
      url=${browserUrl browser}
      profile="$HOME/.mozilla/firefox/service-pc-${name}"
      mkdir -p "$profile"
      exec env MOZ_ENABLE_WAYLAND=1 ${lib.getExe config.programs.firefox.finalPackage} \
        --name ${lib.escapeShellArg (browserWmClass name)} \
        --new-instance \
        --profile "$profile" \
        "$url"
    '';
in
{
  config = lib.mkIf cfg.enable {
    assertions = lib.mapAttrsToList (name: browser: {
      assertion = (browser.url == null) != (browser.urlFile == null);
      message = ''
        gewis.servicePc.browsers.${name} needs exactly one of `url` or `urlFile`.
      '';
    }) cfg.browsers;

    programs.ydotool.enable = lib.mkIf needsKiosk true;

    # libinput treats any keyboard with a scroll wheel as a pointer too, and
    # ydotoold's device has one unless its mouse half is switched off. That
    # pointer is enough for Mutter to draw a cursor on a host that has no
    # mouse; nothing here ever moves or clicks, so the device is keyboard-only.
    systemd.services.ydotoold.serviceConfig.ExecStart = lib.mkIf config.programs.ydotool.enable (
      lib.mkForce "${lib.getExe' pkgs.ydotool "ydotoold"} --socket-path=${config.environment.variables.YDOTOOL_SOCKET} --socket-perm=0660 --mouse-off"
    );

    users.users.${cfg.user}.extraGroups = lib.mkIf needsKiosk [
      config.programs.ydotool.group
    ];

    systemd.user.services = lib.mapAttrs' (
      name: browser:
      lib.nameValuePair (browserUnit name) (sessionUnit {
        description = "${name} browser for the service-PC session";
        exec = "${browserLauncher name browser}";
        startPre = if browser.waitForUrl then "${urlWaiter name browser}" else null;
        startPreSeconds =
          if !browser.waitForUrl then
            0
          else if browser.waitTimeout == 0 then
            null
          else
            browser.waitTimeout + curlSeconds + pollSeconds;
        wmClass = browserWmClass name;
        fullscreen = browser.kiosk;
        restart = "always";
        inherit (browser) workspace monitor;
      })
    ) cfg.browsers;

    programs.firefox = lib.mkIf (cfg.browsers != { }) {
      enable = true;

      policies = {
        OverrideFirstRunPage = "";
        OverridePostUpdatePage = "";
        DisableProfileImport = true;
        DontCheckDefaultBrowser = true;
        NoDefaultBookmarks = true;

        # Every browser force-installs uBlock Origin through the ExtensionSettings
        # policy; force_installed keeps it from being disabled or removed.
        ExtensionSettings = {
          "uBlock0@raymondhill.net" = {
            installation_mode = "force_installed";
            install_url = "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi";
          };
        };
      };

      preferences = {
        "browser.startup.page" = 0;
        "browser.sessionstore.resume_from_crash" = false;
        "browser.shell.checkDefaultBrowser" = false;
        "datareporting.policy.dataSubmissionPolicyBypassNotification" = true;
      };

      # A browser killed before it finished starting (a reboot or power cut
      # shortly after boot) counts as a startup crash. After more than three in
      # six hours Firefox opens a "closed unexpectedly while starting" dialog
      # instead of the page, which nobody at a kiosk can answer. -1 turns the
      # check off. Policies cannot set `toolkit.` preferences, so this goes
      # through AutoConfig.
      autoConfig = ''
        lockPref("toolkit.startup.max_resumed_crashes", -1);
      '';
    };
  };
}
