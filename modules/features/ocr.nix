_: {
  flake.modules.nixos.ocr =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      # Template for a host-agnostic feature that should be opt-in: declare an
      # `enable` option (defaulting to true so this host keeps its current
      # behaviour) and guard the whole body with lib.mkIf. A host can then set
      # `programs.ocr.enable = false` in its hostFact-* module.
      options.programs.ocr.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to install the OCR region screenshot tool.";
      };

      config = lib.mkIf config.programs.ocr.enable {
        environment = {
          systemPackages = with pkgs; [
            (tesseract.override {
              enableLanguages = [
                "eng"
                "ind"
              ];
            })
            grim
            slurp
            (writeShellApplication {
              name = "ocr-region";
              runtimeInputs = [
                grim
                slurp
                tesseract
                wl-clipboard
                libnotify
              ];
              text = ''
                tmp="$(mktemp --suffix=.png)"
                trap 'rm -f "$tmp"' EXIT
                if ! grim -g "$(slurp)" "$tmp"; then
                  exit 1
                fi
                tesseract "$tmp" stdout 2>/dev/null | wl-copy
                notify-send "OCR" "Text copied to clipboard" 2>/dev/null || true
              '';
            })
          ];
        };
      };
    };
}
