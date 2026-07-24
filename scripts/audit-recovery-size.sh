#!/usr/bin/env bash
set -euo pipefail
shopt -s globstar nullglob

product_out="${1:-/opt/twrp9/out/target/product/x20le_wqxga_16_v1}"
recovery_root="${product_out}/recovery/root"

if [[ ! -d "${recovery_root}/sbin" ]]; then
  printf '错误：未找到 recovery 暂存目录：%s\n' "${recovery_root}/sbin" >&2
  exit 1
fi

printf '关键文件的原始大小与 gzip -9 后大小（字节）：\n'
for name in \
  libclang_rt.ubsan_standalone-aarch64-android.so \
  charger init adbd linker64 unzip libziparchive.so libtinyxml2.so \
  libbacktrace.so libunwindstack.so libdexfile.so; do
  file="${recovery_root}/sbin/${name}"
  if [[ -f "${file}" ]]; then
    raw_size="$(stat -c '%s' "${file}")"
    gzip_size="$(gzip -9c "${file}" | wc -c)"
    printf '%-52s %10s %10s\n' "${name}" "${raw_size}" "${gzip_size}"
  fi
done

printf '\n直接依赖 UBSan 运行库的 recovery 可执行文件/共享库：\n'
found=0
for file in "${recovery_root}"/sbin/*; do
  if readelf -d "${file}" 2>/dev/null | grep -q 'libclang_rt'; then
    printf '%s\n' "${file##*/}"
    readelf -d "${file}" 2>/dev/null | grep 'libclang_rt' | sed 's/^/  /'
    found=1
  fi
done
if [[ "${found}" -eq 0 ]]; then
  printf '（无）\n'
fi

printf '\n当前打包结果：\n'
for file in "${product_out}/ramdisk-recovery.img" "${product_out}/recovery.img"; do
  if [[ -f "${file}" ]]; then
    printf '%-24s %10s 字节\n' "${file##*/}" "$(stat -c '%s' "${file}")"
  fi
done

printf '\n按单文件 gzip -9 体积估算的前 35 个文件（压缩字节、原始字节、路径）：\n'
for file in "${recovery_root}"/**/*; do
  if [[ -f "${file}" && ! -L "${file}" ]]; then
    printf '%10s %10s %s\n' \
      "$(gzip -9c "${file}" | wc -c)" \
      "$(stat -c '%s' "${file}")" \
      "${file#${recovery_root}/}"
  fi
done | sort -nr | head -35

printf '\nELF 位数统计：\n'
elf32=0
elf64=0
for file in "${recovery_root}"/**/*; do
  if [[ -f "${file}" && ! -L "${file}" ]]; then
    class="$(readelf -h "${file}" 2>/dev/null | sed -n 's/^[[:space:]]*Class:[[:space:]]*//p' || true)"
    case "${class}" in
      ELF32) elf32=$((elf32 + 1)) ;;
      ELF64) elf64=$((elf64 + 1)) ;;
    esac
  fi
done
printf 'ELF32=%s ELF64=%s\n' "${elf32}" "${elf64}"
