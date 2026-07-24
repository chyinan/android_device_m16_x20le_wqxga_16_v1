#!/usr/bin/env bash
# Android 9 的 envsetup.sh 会在初始化阶段探测尚未定义的变量，不能启用 nounset。
set -eo pipefail

source_root="${TWRP_SOURCE_ROOT:-/opt/twrp9}"
jobs="${TWRP_BUILD_JOBS:-12}"
product="x20le_wqxga_16_v1"
workspace_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
device_tree_source="${workspace_root}/device/m16/${product}"
device_tree_target="${source_root}/device/m16/${product}"

# Windows 工作区中的设备树是唯一真源。每次构建前覆盖同步到 WSL，避免崩溃重启后
# 使用到旧的 BoardConfig、fstab 或探针源码；不使用 --delete，保留源码树内的额外文件。
resolved_device_root="$(realpath -m "${source_root}/device/m16")"
resolved_device_target="$(realpath -m "${device_tree_target}")"
case "${resolved_device_target}" in
  "${resolved_device_root}"/*) ;;
  *)
    printf '错误：设备树目标越界：%s\n' "${resolved_device_target}" >&2
    exit 1
    ;;
esac

install -d "${device_tree_target}"
rsync -a "${device_tree_source}/" "${device_tree_target}/"

python3 "${workspace_root}/tools/subset-twrp-language-font.py" \
  --font "${source_root}/bootable/recovery/gui/theme/extra-languages/fonts/DroidSansFallback.ttf" \
  --language-xml "${source_root}/bootable/recovery/gui/theme/common/languages/en.xml" \
  --language-xml "${source_root}/bootable/recovery/gui/theme/extra-languages/languages/zh_CN.xml" \
  --output "${source_root}/device/m16/${product}/recovery/root/twres/fonts/DroidSansFallback.ttf"

apply_patch_once() {
  local repository="$1"
  local patch_file="$2"

  if git -C "${repository}" apply --check "${patch_file}" 2>/dev/null; then
    git -C "${repository}" apply "${patch_file}"
    printf '已应用补丁：%s\n' "${patch_file#${workspace_root}/}"
    return
  fi

  if git -C "${repository}" apply --check --reverse "${patch_file}" 2>/dev/null; then
    printf '补丁已存在：%s\n' "${patch_file#${workspace_root}/}"
    return
  fi

  printf '错误：补丁既不能应用，也不是已应用状态：%s\n' "${patch_file}" >&2
  exit 1
}

apply_patch_once \
  "${source_root}/bootable/recovery" \
  "${workspace_root}/patches/twrp-9.0/0001-allow-device-size-exclusions.patch"
apply_patch_once \
  "${source_root}/bootable/recovery" \
  "${workspace_root}/patches/twrp-9.0/0002-allow-device-to-exclude-libbacktrace.patch"
apply_patch_once \
  "${source_root}/bootable/recovery" \
  "${workspace_root}/patches/twrp-9.0/0003-reset-hotplug-input-state.patch"
apply_patch_once \
  "${source_root}/bootable/recovery" \
  "${workspace_root}/patches/twrp-9.0/0004-allow-language-whitelist.patch"

recovery_repository="${source_root}/bootable/recovery"
probe_patch="${workspace_root}/patches/twrp-9.0/0005-add-fde-readonly-probe-api.patch"
fde_only_patch="${workspace_root}/patches/twrp-9.0/0006-allow-fde-only-crypto.patch"

# 0006 intentionally changes context introduced by 0005. Once the complete
# stack is present, checking 0005 in reverse would therefore be a false conflict.
if git -C "${recovery_repository}" apply --reverse --check "${fde_only_patch}" 2>/dev/null; then
  grep -Fq 'cryptfs_probe_passwd_readonly' "${recovery_repository}/crypto/fde/cryptfs.h" || {
    printf '错误：0006 已存在，但缺少 0005 的探针 API 标记\n' >&2
    exit 1
  }
  grep -Fq 'CREATE_CRYPTO_BLK_DEV_FLAGS_READ_ONLY' "${recovery_repository}/crypto/fde/cryptfs.cpp" || {
    printf '错误：0006 已存在，但缺少 0005 的只读 dm 标记\n' >&2
    exit 1
  }
  printf '补丁栈已存在：%s + %s\n' "${probe_patch#${workspace_root}/}" "${fde_only_patch#${workspace_root}/}"
else
  apply_patch_once "${recovery_repository}" "${probe_patch}"
  apply_patch_once "${recovery_repository}" "${fde_only_patch}"
fi
input_hotplug_patch="${workspace_root}/patches/twrp-9.0/0007-detect-same-second-input-hotplug.patch"
input_hotplug_diagnostic_patch="${workspace_root}/patches/twrp-9.0/0008-log-input-hotplug-reload-reason.patch"
if git -C "${recovery_repository}" apply --reverse --check "${input_hotplug_diagnostic_patch}" 2>/dev/null; then
  grep -Fq 'lastInputNodeCount' "${recovery_repository}/minuitwrp/events.cpp" || {
    printf '错误：0008 已存在，但缺少 0007 的 event 节点计数逻辑\n' >&2
    exit 1
  }
  printf '输入热插拔补丁栈已存在：%s + %s\n' \
    "${input_hotplug_patch#${workspace_root}/}" \
    "${input_hotplug_diagnostic_patch#${workspace_root}/}"
else
  apply_patch_once "${recovery_repository}" "${input_hotplug_patch}"
  apply_patch_once "${recovery_repository}" "${input_hotplug_diagnostic_patch}"
fi
apply_patch_once \
  "${source_root}/build/make" \
  "${workspace_root}/patches/android-9.0/0001-allow-product-to-exclude-charger.patch"

if [[ "${TWRP_PATCH_ONLY:-0}" == 1 ]]; then
  exit 0
fi

cd "${source_root}"
export USE_CCACHE=1
export ALLOW_MISSING_DEPENDENCIES=true
export LC_ALL=C

source build/envsetup.sh
lunch "omni_${product}-eng"

tw_include_crypto="$(get_build_var TW_INCLUDE_CRYPTO)"
tw_crypto_fde_only="$(get_build_var TW_CRYPTO_FDE_ONLY)"
tw_data_read_only="$(get_build_var TW_DATA_READ_ONLY)"
tw_exclude_mtp="$(get_build_var TW_EXCLUDE_MTP)"
twrp_event_logging="$(get_build_var TWRP_EVENT_LOGGING || true)"
tw_include_crypto_fbe="$(get_build_var TW_INCLUDE_CRYPTO_FBE || true)"
platform_sdk_version="$(get_build_var PLATFORM_SDK_VERSION)"

[[ "${tw_include_crypto}" == true ]] || { printf '错误：TW_INCLUDE_CRYPTO=%s\n' "${tw_include_crypto}" >&2; exit 1; }
[[ "${tw_crypto_fde_only}" == true ]] || { printf '错误：TW_CRYPTO_FDE_ONLY=%s\n' "${tw_crypto_fde_only}" >&2; exit 1; }
[[ "${tw_data_read_only}" != true ]] || { printf '错误：最终版禁止 TW_DATA_READ_ONLY=true\n' >&2; exit 1; }
[[ "${tw_exclude_mtp}" != true ]] || { printf '错误：MTP 最终版禁止 TW_EXCLUDE_MTP=true\n' >&2; exit 1; }
[[ "${twrp_event_logging}" != true ]] || { printf '错误：最终版禁止 TWRP_EVENT_LOGGING=true\n' >&2; exit 1; }
[[ "${tw_include_crypto_fbe}" != true ]] || { printf '错误：TW_INCLUDE_CRYPTO_FBE 意外启用\n' >&2; exit 1; }
[[ "${platform_sdk_version}" == 28 ]] || { printf '错误：PLATFORM_SDK_VERSION=%s\n' "${platform_sdk_version}" >&2; exit 1; }

printf '%s\n' \
  'TW_INCLUDE_CRYPTO=true' \
  'TW_CRYPTO_FDE_ONLY=true' \
  'TW_DATA_READ_ONLY=empty/false' \
  'TW_EXCLUDE_MTP=empty/false' \
  'TWRP_EVENT_LOGGING=empty/false' \
  'TW_INCLUDE_CRYPTO_FBE=empty/false' \
  'PLATFORM_SDK_VERSION=28'

if [[ "${TWRP_BUILD_FDE_PROBE:-0}" == 1 ]]; then
  product_out="${source_root}/out/target/product/${product}"
  probe_artifact_dir="${workspace_root}/out/fde-probe"

  mka fde_probe -j"${jobs}"

  probe_binary="${product_out}/system/bin/fde_probe"
  cryptfs_library="${product_out}/system/lib64/libcryptfsfde.so"
  hardware_library="${product_out}/system/lib64/libhardware.so"
  for artifact in "${probe_binary}" "${cryptfs_library}" "${hardware_library}"; do
    if [[ ! -f "${artifact}" ]]; then
      printf '错误：探针构建产物不存在：%s\n' "${artifact}" >&2
      exit 1
    fi
  done

  install -d "${probe_artifact_dir}"
  install -m 0755 "${probe_binary}" "${probe_artifact_dir}/fde_probe"
  install -m 0755 "${cryptfs_library}" "${probe_artifact_dir}/libcryptfsfde.so"
  install -m 0755 "${hardware_library}" "${probe_artifact_dir}/libhardware.so"

  printf '只读 FDE 探针已打包：%s\n' "${probe_artifact_dir}"
  sha256sum \
    "${probe_artifact_dir}/fde_probe" \
    "${probe_artifact_dir}/libcryptfsfde.so" \
    "${probe_artifact_dir}/libhardware.so"
  exit 0
fi

# 设备树或产品包集合变化后清理安装暂存区，避免旧文件残留进 ramdisk。
m installclean
install -d "out/target/product/${product}/recovery/root"
mka recoveryimage -j"${jobs}"

product_out="${source_root}/out/target/product/${product}"
recovery_root="${product_out}/recovery/root"
built_image="${product_out}/recovery.img"
artifact_dir="${workspace_root}/out/twrp-v7"
artifact_image="${artifact_dir}/recovery.img"
final_image="${workspace_root}/twrp-recovery-M16-MT6797X-9.0-v7-chyinan.img"
stock_image="${workspace_root}/recovery.img"
v3_image="${workspace_root}/twrp-recovery-M16-MT6797X-9.0-touchfix-en-zh-v3.img"
partition_size=16777216
minimum_margin=65536

for required_artifact in "${built_image}" "${stock_image}" "${v3_image}"; do
  if [[ ! -f "${required_artifact}" ]]; then
    printf '错误：缺少最终复核所需文件：%s\n' "${required_artifact}" >&2
    exit 1
  fi
done

image_size="$(stat -c %s "${built_image}")"
image_margin=$((partition_size - image_size))
if (( image_size > partition_size )); then
  printf '错误：recovery.img 超过 16 MiB 分区：%s > %s\n' "${image_size}" "${partition_size}" >&2
  exit 1
fi
if (( image_margin < minimum_margin )); then
  printf '错误：recovery.img 安全余量不足：%s < %s\n' "${image_margin}" "${minimum_margin}" >&2
  exit 1
fi

install -d "${artifact_dir}"
elf_report_tmp="${artifact_dir}/elf-dependencies.txt.tmp"
EXPECTED_TWRP_VERSION=M16-v7-chyinan \
EXPECTED_DATA_POLICY=writable \
EXPECTED_EVENT_LOGGING=disabled \
EXPECTED_MTP=enabled \
  "${workspace_root}/tests/verify-recovery-root.sh" "${recovery_root}" "${elf_report_tmp}"

root_files_tmp="${artifact_dir}/recovery-root-files.txt.tmp"
(
  cd "${recovery_root}"
  find . -mindepth 1 \( -type f -o -type l \) -print | LC_ALL=C sort
) > "${root_files_tmp}"

fstab_tmp="${artifact_dir}/recovery-fstab.txt.tmp"
install -m 0644 "${recovery_root}/etc/twrp.fstab" "${fstab_tmp}"

final_tmp="${final_image}.tmp"
artifact_image_tmp="${artifact_image}.tmp"
install -m 0644 "${built_image}" "${final_tmp}"
install -m 0644 "${built_image}" "${artifact_image_tmp}"
cmp -s "${built_image}" "${final_tmp}"
cmp -s "${built_image}" "${artifact_image_tmp}"
mv -f "${final_tmp}" "${final_image}"
mv -f "${artifact_image_tmp}" "${artifact_image}"
mv -f "${root_files_tmp}" "${artifact_dir}/recovery-root-files.txt"
mv -f "${elf_report_tmp}" "${artifact_dir}/elf-dependencies.txt"
mv -f "${fstab_tmp}" "${artifact_dir}/recovery-fstab.txt"

image_sha256="$(sha256sum "${final_image}" | cut -d ' ' -f 1)"
stock_sha256="$(sha256sum "${stock_image}" | cut -d ' ' -f 1)"
v3_sha256="$(sha256sum "${v3_image}" | cut -d ' ' -f 1)"
manifest_tmp="${artifact_dir}/manifest.txt.tmp"
{
  printf 'artifact=%s\n' "${final_image}"
  printf 'size=%s\n' "${image_size}"
  printf 'partition_size=%s\n' "${partition_size}"
  printf 'margin=%s\n' "${image_margin}"
  printf 'sha256=%s\n' "${image_sha256}"
  printf 'stock_image=%s\n' "${stock_image}"
  printf 'stock_sha256=%s\n' "${stock_sha256}"
  printf 'v3_image=%s\n' "${v3_image}"
  printf 'v3_sha256=%s\n' "${v3_sha256}"
  printf 'root_check=GREEN\n'
  printf 'data_policy=dm-readwrite,rw,journal\n'
  printf 'data_wipe=standard-twrp\n'
  printf 'data_media=/data/media/0->/sdcard\n'
  printf 'input_hotplug=mtime,event-node-count\n'
  printf 'input_event_logging=disabled\n'
  printf 'mtp=enabled,legacy-android-usb\n'
  printf 'languages=en,zh_CN\n'
} > "${manifest_tmp}"
mv -f "${manifest_tmp}" "${artifact_dir}/manifest.txt"

printf 'V7 MTP 最终版镜像已打包：%s\n' "${final_image}"
printf '大小：%s 字节；分区余量：%s 字节\n' "${image_size}" "${image_margin}"
printf 'SHA-256：%s\n' "${image_sha256}"
