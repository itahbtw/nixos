{
  inputs,
  lib,
  ...
}:
let
  secretFile = name: ../../secrets + "/${name}";
  haveSecret = name: builtins.pathExists (secretFile name);

  # sops-nix is only imported once at least one encrypted secret exists, so a
  # fresh clone (and this migration commit) still evaluates. scripts/
  # migrate-secrets-to-sops.sh creates these files.
  enabled = haveSecret "mariadb-website-password";

  # Decrypted paths mirror the encrypted filename under /run/secrets.
  mkSecret = name: {
    sopsFile = secretFile name;
    format = "binary";
    path = "/run/secrets/${name}";
    mode = "0400";
  };
in
{
  flake.modules.nixos.secrets = {
    imports = lib.optional enabled inputs.sops-nix.nixosModules.sops;

    config = lib.mkMerge [
      {
        services = {
          gnome = {
            gnome-keyring = {
              enable = true;
            };
          };
        };

        security = {
          pam = {
            services = {
              greetd = {
                enableGnomeKeyring = true;
              };
            };
          };
        };
      }

      # Use optionalAttrs rather than mkIf: the `sops' option only exists when
      # the module above is imported, and a false mkIf would still define it.
      (lib.optionalAttrs enabled {
        # The age key is generated once by the migration script and must be
        # backed up; without it the encrypted files in secrets/ cannot be
        # decrypted.
        sops = {
          age = {
            keyFile = "/var/lib/sops-nix/key.txt";
          };

          secrets = lib.optionalAttrs (haveSecret "mariadb-website-password") {
            "mariadb-website-password" = mkSecret "mariadb-website-password";
          };
        };
      })

      (lib.optionalAttrs (haveSecret "mariadb-website-password") {
        services = {
          websiteDbPasswordFile = "/run/secrets/mariadb-website-password";
        };
      })
    ];
  };
}
