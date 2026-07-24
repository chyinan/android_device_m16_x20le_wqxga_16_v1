DEVICE_PATH := device/m16/x20le_wqxga_16_v1

# 架构
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-a
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_ABI2 :=
TARGET_CPU_VARIANT := cortex-a53

TARGET_2ND_ARCH := arm
TARGET_2ND_ARCH_VARIANT := armv8-a
TARGET_2ND_CPU_ABI := armeabi-v7a
TARGET_2ND_CPU_ABI2 := armeabi
TARGET_2ND_CPU_VARIANT := cortex-a53

TARGET_BOARD_PLATFORM := mt6797
TARGET_BOOTLOADER_BOARD_NAME := mt6797
TARGET_NO_BOOTLOADER := true
TARGET_NO_RADIOIMAGE := true

# 原厂 recovery.img 的 Android boot header v0 参数。
BOARD_BOOTIMG_HEADER_VERSION := 0
# build/make 会按 lunch 变体追加一次 buildvariant；此处只保留原厂基础参数。
BOARD_KERNEL_CMDLINE := bootopt=64S3,32N2,64N2
BOARD_KERNEL_BASE := 0x40000000
BOARD_KERNEL_OFFSET := 0x00080000
BOARD_RAMDISK_OFFSET := 0x05000000
BOARD_SECOND_OFFSET := 0x00f00000
BOARD_TAGS_OFFSET := 0x04000000
BOARD_PAGE_SIZE := 2048
BOARD_KERNEL_PAGESIZE := 2048
BOARD_FLASH_BLOCK_SIZE := 131072

# Android 9 build/make 只会自动传递 base 和 pagesize；其余原厂 header 参数必须显式传给 mkbootimg。
BOARD_MKBOOTIMG_ARGS := --header_version $(BOARD_BOOTIMG_HEADER_VERSION) \
    --kernel_offset $(BOARD_KERNEL_OFFSET) \
    --ramdisk_offset $(BOARD_RAMDISK_OFFSET) \
    --second_offset $(BOARD_SECOND_OFFSET) \
    --tags_offset $(BOARD_TAGS_OFFSET)

# 完整复用原厂 Image.gz + appended DTB。
# 原厂 header 的 dt_size 为 0，因此不得设置 BOARD_DTB_OFFSET 或追加第二份 DTB。
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilt/kernel
BOARD_KERNEL_IMAGE_NAME := kernel
BOARD_KERNEL_SEPARATED_DT := false

# A-only，存在独立 recovery 分区；不使用 recovery-as-boot。
BOARD_HAS_NO_RECOVERY := false
BOARD_USES_RECOVERY_AS_BOOT := false
BOARD_BUILD_SYSTEM_ROOT_IMAGE := false
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 16777216
BOARD_BOOTIMAGE_PARTITION_SIZE := 16777216

# 分区与文件系统
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/recovery.fstab
TARGET_USERIMAGES_USE_EXT4 := true
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_CACHEIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_USERDATAIMAGE_FILE_SYSTEM_TYPE := ext4
TARGET_COPY_OUT_VENDOR := vendor
BOARD_HAS_LARGE_FILESYSTEM := true

# 仅集成已由阶段 A 验证的传统全盘加密；不引入 FBE/Keymaster 服务闭包。
TW_INCLUDE_CRYPTO := true
TW_CRYPTO_FDE_ONLY := true
# 最终版使用标准 TWRP 可写 /data：支持备份、恢复、双清/三清和 Format Data。
# 独立 fde_probe 仍在其自身代码中强制使用只读 dm 映射与 ro,noload 挂载。
RECOVERY_SDCARD_ON_DATA := true
# 保留独立探针构建目标；fde_probe 仍不进入 recovery ramdisk。
TW_BUILD_FDE_PROBE := true
TW_NO_USB_STORAGE := true
TW_NO_EXFAT := true
TW_NO_EXFAT_FUSE := true
TW_EXCLUDE_NTFS_3G := true
TW_EXCLUDE_BASH := true
TW_EXCLUDE_NANO := true
TW_EXCLUDE_PYTHON := true
TW_EXCLUDE_TZDATA := true
TW_EXTRA_LANGUAGES := false

# TWRP 9.0 默认会把 common/languages 整个目录打包；本设备只保留英文与简体中文。
TW_LANGUAGE_WHITELIST := en zh_CN
TW_LANGUAGE_FONT_WHITELIST := DroidSansFallback.ttf
TW_LANGUAGE_FONT_PATH := $(DEVICE_PATH)/recovery/root/twres/fonts

# recovery 分区只有 16 MiB；当前 ramdisk 中没有 32 位 ELF 消费者。
# Android 9 的 CFI include-path 规则不会被产品 exclude-path 覆盖；旧设备 recovery 关闭 CFI 后，
# 不再携带无消费者的 32 位 linker 和 UBSan 运行库。
ENABLE_CFI := false
TW_EXCLUDE_32_BIT_LINKER := true
TW_EXCLUDE_UBSAN_RUNTIME := true
TW_EXCLUDE_LIBBACKTRACE := true

# 显示控制器原生模式为 2560x1600；Android 的 270 度 SurfaceFlinger 属性
# 不能直接复用于 TWRP，否则会把原本的横屏再次旋转成竖屏。
TW_THEME := landscape_hdpi
TW_ROTATION := 0

# 该设备熄屏时会切断 ELAN 所在的独立 USB host，导致触摸节点热拔出。
# Recovery 阶段保持屏幕点亮，避免触摸设备在操作过程中消失。
TW_NO_SCREEN_TIMEOUT := true

# ELAN 04f3:2f05 由内建 hid-multitouch 驱动提供。
# 不绑定 event6；排除无真实触摸输入的虚拟 mtk-tpd。
TW_INPUT_BLACKLIST := "mtk-tpd"
RECOVERY_TOUCHSCREEN_SWAP_XY := true
# 实机确认当前横屏映射为 180 度反向。GSI affine 校准同时翻转原始 X/Y；
# 在 TWRP 已先 SWAP_XY 的坐标链中，等价结果是只翻转输出 Y。
RECOVERY_TOUCHSCREEN_FLIP_Y := true

# 保留 TWRP 默认 legacy android_usb ADB 配置；设备运行态 sys.usb.configfs=0。
TW_EXCLUDE_DEFAULT_USB_INIT := false

# 初次启动诊断
TWRP_INCLUDE_LOGCAT := false
TARGET_USES_LOGD := false
TW_DEVICE_VERSION := M16-v7-chyinan

# 与原厂镜像声明保持一致。
PLATFORM_VERSION := 8.0.0
PLATFORM_SECURITY_PATCH := 2018-02-05
VENDOR_SECURITY_PATCH := 2018-02-05
