LOCAL_PATH := $(call my-dir)

include $(CLEAR_VARS)
LOCAL_MODULE := fde_probe
LOCAL_MODULE_TAGS := optional
LOCAL_MULTILIB := 64
LOCAL_SRC_FILES := fde_probe.cpp
LOCAL_C_INCLUDES := bootable/recovery/crypto/fde
LOCAL_SHARED_LIBRARIES := libcryptfsfde libc++
LOCAL_CFLAGS := -Wall -Wextra -Werror
# 探针只会在 recovery 中运行；该 ramdisk 没有 /system/bin/linker64。
LOCAL_LDFLAGS := -Wl,-dynamic-linker,/sbin/linker64
LOCAL_MODULE_PATH := $(TARGET_OUT_EXECUTABLES)
include $(BUILD_EXECUTABLE)
