_: {
  # No credentials are stored in this repository. This module only enables the
  # GNOME Keyring Secret Service provider used by the desktop session; the
  # website database password is read from a root-only file outside the repo.
  flake.modules.nixos.keyring = {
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
  };
}
