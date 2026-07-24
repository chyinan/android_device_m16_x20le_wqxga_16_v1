DEVICE_PATH := device/m16/x20le_wqxga_16_v1

PRODUCT_COPY_FILES += \
    $(DEVICE_PATH)/recovery.fstab:recovery/root/etc/twrp.fstab \
    $(DEVICE_PATH)/recovery/root/init.recovery.mt6797.rc:recovery/root/init.recovery.mt6797.rc \
    $(DEVICE_PATH)/recovery/root/ueventd.mt6797.rc:recovery/root/ueventd.mt6797.rc

PRODUCT_PROPERTY_OVERRIDES += \
    ro.product.device=x20le_wqxga_16_v1 \
    ro.hardware=mt6797 \
    ro.sf.hwrotation=0 \
    ro.treble.enabled=true
