# Partitions and LVM volumes for the workstation, applied with disko from a live USB
# (wipes the disk). The tmpfs root and the /persist bind mounts are in
# configuration.nix ("Ephemeral root").
{
  disko.devices = {
    disk.main = {
      type = "disk";
      # The only internal disk; check `lsblk` on the live USB before formatting.
      device = "/dev/nvme0n1";
      content = {
        type = "gpt";
        partitions = {
          ESP = {
            size = "1G";
            type = "EF00";
            content = {
              type = "filesystem";
              format = "vfat";
              mountpoint = "/boot";
              mountOptions = [
                "fmask=0077"
                "dmask=0077"
              ];
            };
          };
          lvm = {
            size = "100%";
            content = {
              type = "lvm_pv";
              vg = "pool";
            };
          };
        };
      };
    };

    # About 315 GB of the volume group stays unallocated, so any volume can
    # grow later without a live USB: lvextend -r -L +20G pool/<name>.
    lvm_vg.pool = {
      type = "lvm_vg";
      lvs = {
        nix = {
          size = "100G";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/nix";
            mountOptions = [ "noatime" ];
          };
        };
        # Small on purpose: journald caps itself at 10% of this filesystem,
        # and rootful podman images (/var/lib/containers) land here too.
        persist = {
          size = "5G";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/persist";
          };
        };
        swap = {
          size = "8G";
          content.type = "swap";
        };
        home = {
          size = "500G";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/home";
          };
        };
      };
    };

    nodev."/" = {
      fsType = "tmpfs";
      mountOptions = [
        "size=4G"
        "mode=755"
      ];
    };
  };
}
