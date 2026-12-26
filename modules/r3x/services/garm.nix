{
  r3x.services.garm = {
    nixos =
      {
        config,
        hostSettings,
        lib,
        pkgs,
        ...
      }:
      let
        cfg = config.settings.garm;

        secretsDir = "/persist/etc/garm";
        stateDir = "/persist/lib/garm";

        jwtSecretFile = "${secretsDir}/garm-jwt-secret";
        dbPassphraseFile = "${secretsDir}/garm-db-passphrase";

        hostName =
          if config.networking.domain != null then
            "${config.networking.hostName}.${config.networking.domain}"
          else
            config.networking.hostName;

        callbackURL =
          if cfg.callback_url != null then
            cfg.callback_url
          else
            "http://${hostName}:${toString cfg.apiserver_port}";

        # The Incus credentials and the server certificate are host secrets.
        # Their age files live next to the host's SSH keys and are decrypted
        # into tmpfs; until they exist the plain files are expected under
        # /persist/etc/garm/.
        # settings.hostDir (the host's directory in the project tree) is provided
        # by the project's host glue.
        hostDir =
          if config ? settings && config.settings ? hostDir && config.settings.hostDir != null then
            config.settings.hostDir
          else
            throw "r3x.services.garm: settings.hostDir is not set (the host glue must provide it)";
        secretFile = name: hostDir + "/secrets/${name}.age";
        hasSecret = name: builtins.pathExists (secretFile name);
        configuredFiles = {
          garm_cert = cfg.client_certificate;
          garm_key = cfg.client_key;
          garm_server_cert = cfg.tls_server_certificate;
        };
        linkedFiles = lib.filterAttrs (
          _: path: path != null && lib.hasPrefix "/etc/garm/" path
        ) configuredFiles;

        # GARM has no notion of projects: project isolation is expressed as one
        # external provider per Incus project, each with its own config file
        # passed to the provider executable via GARM_PROVIDER_CONFIG_FILE. Pools
        # then select a project by provider name, which is why the provider is
        # named after the project and must stay stable.
        providerConfig =
          project:
          (pkgs.formats.toml { }).generate "garm-provider-incus-${project}.toml" (
            {
              inherit (cfg)
                url
                client_certificate
                client_key
                instance_type
                include_default_profile
                secure_boot
                image_remotes
                ;
              project_name = project;
            }
            // lib.optionalAttrs (cfg.tls_server_certificate != null) {
              inherit (cfg) tls_server_certificate;
            }
            // lib.optionalAttrs (cfg.tls_ca != null) {
              inherit (cfg) tls_ca;
            }
          );

        mkProvider = project: {
          name = project;
          description = "Incus project ${project}";
          provider_type = "external";
          external = {
            provider_executable = lib.getExe pkgs.garm-provider-incus;
            config_file = providerConfig project;
          };
        };

        # GARM cannot read its JWT secret and database passphrase from a file, so
        # they are rendered into the runtime config on every start. Generate them
        # once into /persist, which survives a container redeploy.
        generateSecrets = pkgs.writeShellScript "garm-generate-secrets" ''
          set -eu
          umask 077

          install -d -m 0750 -o root -g garm "${secretsDir}"
          install -d -m 0700 -o garm -g garm "${stateDir}"

          generate() {
            file="$1"
            length="$2"
            if [ -s "$file" ]; then
              return
            fi
            tr -dc 'A-Za-z0-9' < /dev/urandom | head -c "$length" > "$file"
            chmod 0400 "$file"
          }

          generate "${jwtSecretFile}" 48
          generate "${dbPassphraseFile}" 32
        '';
      in
      {
        options.settings.garm = lib.mkOption {
          default = hostSettings.garm or { };
          defaultText = lib.literalExpression "hostSettings.garm";
          description = ''
            GARM configuration for hosts using the `garmcontainer` template.
            Values are read from the `garm` attribute of the host's
            `settings.json`, which is passed in as `hostSettings`.
          '';
          type = lib.types.submodule {
            options = {
              url = lib.mkOption {
                type = lib.types.str;
                example = "https://garm.example.com:8443";
                description = "Incus API endpoint the runner instances are created on.";
              };
              client_certificate = lib.mkOption {
                type = lib.types.str;
                example = "/etc/garm/w2020.crt";
                description = "Client certificate used to authenticate against the Incus API.";
              };
              client_key = lib.mkOption {
                type = lib.types.str;
                example = "/etc/garm/w2020.key";
                description = "Client key used to authenticate against the Incus API.";
              };
              tls_server_certificate = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
                example = "/etc/garm/w2020-server.crt";
                description = ''
                  Certificate of the Incus API server. Required when it uses a
                  self-signed certificate, which is the Incus default.
                '';
              };
              tls_ca = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
                example = "/etc/garm/ca.crt";
                description = "CA used to verify the Incus API when it runs in PKI mode.";
              };
              projects = lib.mkOption {
                type = lib.types.listOf lib.types.str;
                example = [
                  "ic-runners"
                  "ic-daily-dev01-develop"
                ];
                description = ''
                  Incus projects that can host runners. Each project becomes a
                  GARM provider named after the project; pools pick one with
                  `--provider-name <project>`. Every project must already exist
                  and contain the profiles used as pool flavors.
                '';
              };
              instance_type = lib.mkOption {
                type = lib.types.enum [
                  "container"
                  "virtual-machine"
                ];
                default = "container";
                description = "Incus instance type used for runners.";
              };
              include_default_profile = lib.mkOption {
                type = lib.types.bool;
                default = false;
                description = ''
                  Attach the `default` Incus profile in addition to the profile
                  selected by the pool flavor.
                '';
              };
              secure_boot = lib.mkOption {
                type = lib.types.bool;
                default = false;
                description = "Enable secure boot for runner virtual machines.";
              };
              image_remotes = lib.mkOption {
                type = lib.types.attrsOf (
                  lib.types.submodule {
                    options = {
                      addr = lib.mkOption { type = lib.types.str; };
                      public = lib.mkOption { type = lib.types.bool; };
                      protocol = lib.mkOption {
                        type = lib.types.enum [ "simplestreams" ];
                        default = "simplestreams";
                      };
                      skip_verify = lib.mkOption {
                        type = lib.types.bool;
                        default = false;
                      };
                    };
                  }
                );
                default = {
                  images = {
                    addr = "https://images.linuxcontainers.org";
                    public = true;
                    protocol = "simplestreams";
                    skip_verify = false;
                  };
                };
                description = ''
                  Incus image remotes available to the provider. Images used for
                  pools must ship cloud-init, i.e. the `/cloud` variants.
                '';
              };
              apiserver_bind = lib.mkOption {
                type = lib.types.str;
                default = "0.0.0.0";
                description = "Address the GARM API binds to; runners fetch their metadata from it.";
              };
              apiserver_port = lib.mkOption {
                type = lib.types.port;
                default = 9997;
                description = "Port the GARM API listens on.";
              };
              callback_url = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
                description = ''
                  URL runners report their status to. Defaults to
                  `http://<host>.<domain>:<apiserver_port>`, which requires the
                  host name to resolve from the runner instances.
                '';
              };
              webui = lib.mkOption {
                type = lib.types.bool;
                default = true;
                description = "Serve the GARM web UI on the API port.";
              };
            };
          };
        };

        config = {
          services.garm = {
            enable = true;
            settings = {
              apiserver = {
                bind = cfg.apiserver_bind;
                port = cfg.apiserver_port;
                webui.enable = cfg.webui;
              };
              default.callback_url = callbackURL;
              jwt_auth.secret._secret = jwtSecretFile;
              database = {
                passphrase._secret = dbPassphraseFile;
                sqlite3 = {
                  db_file = "${stateDir}/garm.db";
                  busy_timeout_seconds = 5;
                };
              };
              logging = {
                log_level = "info";
                log_format = "text";
              };
              provider = map mkProvider cfg.projects;
            };
          };

          users.groups.garm = { };
          users.users.garm = {
            isSystemUser = true;
            group = "garm";
            home = stateDir;
            description = "GARM runner manager";
          };

          vaultix.secrets = lib.mapAttrs' (
            name: _:
            lib.nameValuePair name {
              file = secretFile name;
              owner = "root";
              group = "garm";
              mode = "0440";
            }
          ) (lib.filterAttrs (name: _: hasSecret name) linkedFiles);

          systemd.tmpfiles.rules = [
            "d ${secretsDir} 0750 root garm -"
            "d ${stateDir} 0700 garm garm -"
          ]
          # Expose the Incus credentials and server certificate on the paths
          # configured in settings.json, from tmpfs when they are repo secrets
          # and from /persist otherwise.
          ++ lib.mapAttrsToList (
            name: path:
            "L+ ${path} - - - - "
            + (if hasSecret name then config.vaultix.secrets.${name}.path else "/persist${path}")
          ) linkedFiles;

          systemd.services.garm-secrets = {
            description = "Generate GARM JWT secret and database passphrase";
            wantedBy = [ "multi-user.target" ];
            before = [ "garm.service" ];
            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
              ExecStart = generateSecrets;
            };
          };

          systemd.services.garm = {
            requires = [ "garm-secrets.service" ];
            after = [ "garm-secrets.service" ];
            serviceConfig = {
              # The database and the secrets live on /persist, which a dynamic
              # user cannot own.
              DynamicUser = lib.mkForce false;
              User = lib.mkForce "garm";
              Group = lib.mkForce "garm";
              StateDirectory = lib.mkForce [ ];
            };
          };

          networking.firewall.allowedTCPPorts = lib.optional (
            cfg.apiserver_bind != "127.0.0.1"
          ) cfg.apiserver_port;
        };
      };
  };
}
