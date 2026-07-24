LOCAL_PATH := $(call my-dir)

ifneq ($(filter x20le_wqxga_16_v1,$(TARGET_DEVICE)),)
include $(call all-makefiles-under,$(LOCAL_PATH))
endif
