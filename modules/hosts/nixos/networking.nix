_: {
  flake.modules.nixos.hostFact-nixos-networking = _: {
    networking = {
      hostName = "nixos";

      networkmanager = {
        enable = true;
      };
    };
  };
}
