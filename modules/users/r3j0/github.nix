{
  users,
  ...
}:
{
  den.aspects."r3j0".includes = [
    users.r3j0.github
  ];

  users.r3j0.github =
    { user, ... }:
    let
      githubUser = user.githubUser or user.userName;
    in
    {
      homeManager =
        {
          config,
          osConfig,
          lib,
          ...
        }:
        {
          programs.gh.settings.git_protocol = "https";

          xdg.configFile."gh/hosts.yml" =
            lib.mkIf
              (
                config.programs.gh.enable
                && (osConfig.vaultix.enable or false)
                && (osConfig.vaultix.templates or { }) ? gh_hosts_r3j0
              )
              {
                source = config.lib.file.mkOutOfStoreSymlink osConfig.vaultix.templates.gh_hosts_r3j0.path;
              };
        };

      provides.to-hosts.nixos =
        {
          config,
          host,
          lib,
          ...
        }:
        let
          regionDir =
            if config ? settings && config.settings ? region && config.settings.region != null then
              config.settings.region
            else
              "home";
          ghTokenPath = ../../../regions + "/${regionDir}/users/r3j0/secrets/gh_token.age";
        in
        lib.optionalAttrs (!host.iso) (
          lib.mkIf (config.vaultix.enable && builtins.pathExists ghTokenPath) {
            vaultix = {
              secrets.gh_token_r3j0 = {
                file = ghTokenPath;
                owner = "r3j0";
                mode = "0400";
              };

              templates.gh_hosts_r3j0 = {
                owner = "r3j0";
                mode = "0400";
                content = ''
                  github.com:
                    git_protocol: https
                    users:
                      ${githubUser}:
                        oauth_token: ${config.vaultix.placeholder.gh_token_r3j0}
                    user: ${githubUser}
                '';
              };
            };
          }
        );
    };
}
