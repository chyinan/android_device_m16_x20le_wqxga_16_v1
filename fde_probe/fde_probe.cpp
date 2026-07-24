#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <linux/fs.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mount.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <unistd.h>

#include "cryptfs.h"

namespace {

constexpr char kUserdataBlockDevice[] =
    "/dev/block/platform/mtk-msdc.0/11230000.msdc0/by-name/userdata";
constexpr char kMetadataBlockDevice[] =
    "/dev/block/platform/mtk-msdc.0/11230000.msdc0/by-name/metadata";
constexpr char kMountPoint[] = "/mnt/fde_probe";
constexpr char kMappingLabel[] = "fde_probe_userdata";
constexpr char kDefaultPassword[] = "default_password";

bool IsBlockDevice(const char* path) {
  struct stat stat_buffer;
  if (stat(path, &stat_buffer) != 0) {
    fprintf(stderr, "FDE_PROBE_ERROR stage=stat_block_device errno=%d\n", errno);
    return false;
  }
  if (!S_ISBLK(stat_buffer.st_mode)) {
    fprintf(stderr, "FDE_PROBE_ERROR stage=validate_block_device\n");
    return false;
  }
  return true;
}

bool IsBlockDeviceReadOnly(const char* path) {
  const int fd = open(path, O_RDONLY | O_CLOEXEC);
  if (fd < 0) {
    fprintf(stderr, "FDE_PROBE_ERROR stage=open_dm_readonly errno=%d\n", errno);
    return false;
  }

  int read_only = 0;
  const int ioctl_result = ioctl(fd, BLKROGET, &read_only);
  const int saved_errno = errno;
  close(fd);
  if (ioctl_result != 0 || read_only != 1) {
    fprintf(stderr, "FDE_PROBE_ERROR stage=verify_dm_readonly errno=%d\n",
            ioctl_result != 0 ? saved_errno : 0);
    return false;
  }
  return true;
}

class ProbeCleanup {
 public:
  ProbeCleanup() = default;
  ProbeCleanup(const ProbeCleanup&) = delete;
  ProbeCleanup& operator=(const ProbeCleanup&) = delete;

  ~ProbeCleanup() {
    if (!cleanup_attempted_) {
      Cleanup();
    }
  }

  void MountPointCreated() { mount_point_created_ = true; }
  void MappingCreated() { mapping_created_ = true; }
  void Mounted() { mounted_ = true; }

  bool Cleanup() {
    cleanup_attempted_ = true;
    bool clean = true;

    if (mounted_) {
      if (umount2(kMountPoint, 0) != 0) {
        fprintf(stderr, "FDE_PROBE_ERROR stage=unmount errno=%d\n", errno);
        clean = false;
      } else {
        mounted_ = false;
      }
    }

    if (mapping_created_ && !mounted_) {
      if (delete_crypto_blk_dev(kMappingLabel) != 0) {
        fprintf(stderr, "FDE_PROBE_ERROR stage=remove_mapping\n");
        clean = false;
      } else {
        mapping_created_ = false;
      }
    }

    if (mount_point_created_ && !mounted_) {
      if (rmdir(kMountPoint) != 0) {
        fprintf(stderr, "FDE_PROBE_ERROR stage=remove_mount_point errno=%d\n", errno);
        clean = false;
      } else {
        mount_point_created_ = false;
      }
    }

    return clean && !mounted_ && !mapping_created_ && !mount_point_created_;
  }

 private:
  bool mount_point_created_ = false;
  bool mapping_created_ = false;
  bool mounted_ = false;
  bool cleanup_attempted_ = false;
};

}

int main(int argc, char** argv) {
  static_cast<void>(argv);
  if (argc != 1) {
    fprintf(stderr, "FDE_PROBE_ERROR stage=arguments\n");
    return 2;
  }

  umask(077);
  if (!IsBlockDevice(kUserdataBlockDevice) ||
      !IsBlockDevice(kMetadataBlockDevice)) {
    return 3;
  }

  ProbeCleanup cleanup;
  if (mkdir(kMountPoint, 0700) != 0) {
    fprintf(stderr, "FDE_PROBE_ERROR stage=create_mount_point errno=%d\n", errno);
    return 4;
  }
  cleanup.MountPointCreated();

  char crypto_blkdev[PATH_MAX] = {0};
  if (cryptfs_probe_passwd_readonly(
          kUserdataBlockDevice, kMetadataBlockDevice, "ext4",
          kDefaultPassword, kMappingLabel, crypto_blkdev,
          sizeof(crypto_blkdev)) != 0) {
    fprintf(stderr, "FDE_PROBE_ERROR stage=derive_and_map\n");
    return cleanup.Cleanup() ? 5 : 20;
  }
  cleanup.MappingCreated();

  if (!IsBlockDeviceReadOnly(crypto_blkdev)) {
    return cleanup.Cleanup() ? 6 : 20;
  }

  constexpr unsigned long kMountFlags =
      MS_RDONLY | MS_NOATIME | MS_NODEV | MS_NOSUID;
  if (mount(crypto_blkdev, kMountPoint, "ext4", kMountFlags, "noload") != 0) {
    fprintf(stderr, "FDE_PROBE_ERROR stage=mount_readonly errno=%d\n", errno);
    return cleanup.Cleanup() ? 6 : 20;
  }
  cleanup.Mounted();

  struct statvfs filesystem_status;
  if (statvfs(kMountPoint, &filesystem_status) != 0 ||
      (filesystem_status.f_flag & ST_RDONLY) == 0) {
    fprintf(stderr, "FDE_PROBE_ERROR stage=verify_readonly errno=%d\n", errno);
    return cleanup.Cleanup() ? 7 : 20;
  }

  char media_path[PATH_MAX];
  const int media_path_length =
      snprintf(media_path, sizeof(media_path), "%s/media", kMountPoint);
  struct stat media_status;
  const bool media_exists =
      media_path_length > 0 &&
      static_cast<size_t>(media_path_length) < sizeof(media_path) &&
      lstat(media_path, &media_status) == 0 && S_ISDIR(media_status.st_mode);
  if (!media_exists) {
    fprintf(stderr, "FDE_PROBE_ERROR stage=verify_media\n");
    return cleanup.Cleanup() ? 8 : 20;
  }

  printf("FDE_PROBE_MAPPING device=%s dm_readonly=1 flags=ro,noload media_exists=1\n",
         crypto_blkdev);
  if (!cleanup.Cleanup()) {
    fprintf(stderr, "FDE_PROBE_CLEANUP_FAILED\n");
    return 20;
  }

  printf("FDE_PROBE_OK cleanup=ok\n");
  return 0;
}
