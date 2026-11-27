_: {
  flake.modules.nixos.screen-mirror =
    { pkgs, ... }:
    {
      environment = {
        systemPackages = with pkgs; [
          wl-mirror
          (writeShellApplication {
            name = "screen-mirror-toggle";
            runtimeInputs = [
              wl-mirror
              umbriel
              coreutils
              procps
              libnotify
            ];
            text = ''
              set -eu

              source_output="''${1:-eDP-1}"
              target_output="''${2:-HDMI-A-1}"
              pidfile="''${XDG_RUNTIME_DIR:-/tmp}/screen-mirror.pid"
              output_key="output.\"$target_output\".position"
              parked_position="[10000, 0]"

              # Park the target outside the pointer's reach so the cursor can
              # never cross onto a separate desktop while mirroring.
              park_target() {
                umbriel config set "$output_key" "$parked_position" 2>/dev/null || true
              }
              restore_target() {
                umbriel config unset "$output_key" 2>/dev/null || true
              }

              if [ -f "$pidfile" ] && kill -0 "$(cat "$pidfile")" 2>/dev/null; then
                kill "$(cat "$pidfile")" 2>/dev/null || true
                rm -f "$pidfile"
                pkill -f "wl-mirror.*$source_output" 2>/dev/null || true
                restore_target
                notify-send "Screen mirror" \
                  "Stopped ($source_output → $target_output)" 2>/dev/null || true
                exit 0
              fi

              rm -f "$pidfile"
              pkill -f "wl-mirror.*$source_output" 2>/dev/null || true

              park_target
              wl-mirror --show-cursor --fullscreen-output "$target_output" \
                "$source_output" >/dev/null 2>&1 &
              mirror_pid=$!
              echo "$mirror_pid" > "$pidfile"

              # Restore the normal two-monitor layout if the mirror exits on
              # its own, for example when the target output is unplugged.
              (
                while kill -0 "$mirror_pid" 2>/dev/null; do
                  sleep 1
                done
                if [ -f "$pidfile" ] && [ "$(cat "$pidfile")" = "$mirror_pid" ]; then
                  restore_target
                  rm -f "$pidfile"
                fi
              ) &

              notify-send "Screen mirror" \
                "Mirroring $source_output → $target_output" 2>/dev/null || true
            '';
          })
        ];
      };
    };
}
