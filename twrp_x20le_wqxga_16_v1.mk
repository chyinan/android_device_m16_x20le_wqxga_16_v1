# 必须在产品继承展开前声明，供 Android 9 embedded.mk 的兼容补丁读取。
TW_EXCLUDE_CHARGER := true

$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base.mk)
$(call inherit-product, vendor/omni/config/common.mk)
$(call inherit-product, device/m16/x20le_wqxga_16_v1/device.mk)

PRODUCT_DEVICE := x20le_wqxga_16_v1
PRODUCT_NAME := twrp_x20le_wqxga_16_v1
PRODUCT_BRAND := M16
PRODUCT_MODEL := M16
PRODUCT_MANUFACTURER := M16
PRODUCT_RELEASE_NAME := M16
