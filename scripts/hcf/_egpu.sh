# Sourced by scripts/infra/game, and inlined into the eGPU scripts in
# hosts/workstation/configuration.nix. The udev rules there match the same
# ATTRS{removable} on their own.

# Prints the sysfs directory of the eGPU's DRM card; fails if none is
# attached. Thunderbolt-attached PCI devices are the ones the kernel marks
# removable.
egpu_card() {
    local removable
    for removable in /sys/class/drm/card*/device/removable; do
        if [ -e "$removable" ] && [ "$(cat "$removable")" = removable ]; then
            echo "${removable%/device/removable}"
            return 0
        fi
    done
    return 1
}
