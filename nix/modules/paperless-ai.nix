{ config, lib, pkgs, ... }:
let
  cfg = config.services.paperless-ai;

  formatValue = value:
    if builtins.isBool value then
      if value then "yes" else "no"
    else
      toString value;

  envVars =
    lib.mapAttrsToList (name: value: "${name}=${formatValue value}") cfg.settings;
in
{
  options.services.paperless-ai = {
    enable = lib.mkEnableOption "paperless-ai service";

    package = lib.mkPackageOption pkgs "paperless-ai" {
      default = [ "paperless-ai" ];
      example = "paperless-ai";
    };

    host = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Bind host for paperless-ai.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 3000;
      description = "Listen port for paperless-ai.";
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Open the configured paperless-ai port in the firewall.";
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "paperless-ai";
      description = "User account running paperless-ai.";
    };

    group = lib.mkOption {
      type = lib.types.str;
      default = "paperless-ai";
      description = "Primary group running paperless-ai.";
    };

    dataDir = lib.mkOption {
      type = lib.types.path;
      default = "/var/lib/paperless-ai";
      description = "State directory for runtime data and .env storage.";
    };

    environmentFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "Path to a systemd EnvironmentFile containing secrets.";
    };

    settings = lib.mkOption {
      type = lib.types.attrsOf (lib.types.oneOf [ lib.types.str lib.types.int lib.types.bool ]);
      default = { };
      example = {
        PAPERLESS_API_URL = "http://127.0.0.1:28981/api";
        AI_PROVIDER = "ollama";
        OLLAMA_API_URL = "http://127.0.0.1:11434";
        SCAN_INTERVAL = "*/10 * * * *";
      };
      description = "Additional environment variables passed to paperless-ai.";
    };
  };

  config = lib.mkIf cfg.enable {
    users.groups = lib.mkIf (cfg.group == "paperless-ai") {
      paperless-ai = { };
    };

    users.users = lib.mkIf (cfg.user == "paperless-ai") {
      paperless-ai = {
        isSystemUser = true;
        group = cfg.group;
        home = cfg.dataDir;
        createHome = true;
      };
    };

    systemd.tmpfiles.rules = [
      "d ${toString cfg.dataDir} 0750 ${cfg.user} ${cfg.group} -"
      "d ${toString cfg.dataDir}/data 0750 ${cfg.user} ${cfg.group} -"
    ];

    systemd.services.paperless-ai = {
      description = "paperless-ai";
      wantedBy = [ "multi-user.target" ];
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];

      preStart = ''
        install -d -m 0750 -o ${cfg.user} -g ${cfg.group} ${toString cfg.dataDir}/data
        install -m 0640 -o ${cfg.user} -g ${cfg.group} /dev/null ${toString cfg.dataDir}/data/.env
      '';

      environment = [
        "NODE_ENV=production"
        "PAPERLESS_AI_PORT=${toString cfg.port}"
        "PAPERLESS_AI_HOST=${cfg.host}"
      ] ++ envVars;

      serviceConfig = {
        Type = "simple";
        User = cfg.user;
        Group = cfg.group;
        WorkingDirectory = toString cfg.dataDir;
        ExecStart = "${cfg.package}/bin/paperless-ai";
        Restart = "on-failure";
        RestartSec = "5s";

        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        ProtectControlGroups = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        RestrictNamespaces = true;
        LockPersonality = true;
        MemoryDenyWriteExecute = false;
        ReadWritePaths = [ (toString cfg.dataDir) ];
      } // lib.optionalAttrs (cfg.environmentFile != null) {
        EnvironmentFile = cfg.environmentFile;
      };
    };

    networking.firewall.allowedTCPPorts =
      lib.mkIf cfg.openFirewall [ cfg.port ];
  };
}
