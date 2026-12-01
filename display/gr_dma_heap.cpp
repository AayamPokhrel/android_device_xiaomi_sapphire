// SPDX-License-Identifier: BSD-3-Clause

#include <BufferAllocator/BufferAllocator.h>
#include <android-base/unique_fd.h>
#include <cutils/properties.h>
#include <log/log.h>
#include <vmmem.h>

#include <cerrno>
#include <limits>

#include "gr_allocator.h"

namespace gralloc {
namespace {

// Camera and trusted display use a CMA buffer lent to specific secure VMs.
int LendDisplayBuffer(int fd, uint64_t usage) {
  auto vmmem = VmMem::CreateVmMem();
  if (!vmmem) return -ENODEV;

  VmPerm perms;
  auto add_vm = [&](const char *name, uint32_t access) {
    VmHandle vm = vmmem->FindVmByName(name);
    if (vm < 0) return false;
    perms.emplace_back(vm, access);
    return true;
  };

  if (usage & GRALLOC_USAGE_PRIVATE_SECURE_DISPLAY) {
    if (!add_vm("qcom,cp_sec_display", VMMEM_READ)) return -ENODEV;
  } else {
    if ((usage & GRALLOC_USAGE_PRIVATE_CDSP) &&
        !add_vm("qcom,cp_cdsp", VMMEM_READ | VMMEM_WRITE | VMMEM_EXEC)) return -ENODEV;
    const bool preview = usage & BufferUsage::COMPOSER_OVERLAY;
    if ((!preview || !property_get_bool("vendor.gralloc.secure_preview_only", false)) &&
        !add_vm("qcom,cp_camera", VMMEM_READ | VMMEM_WRITE)) return -ENODEV;
    if (preview && !add_vm("qcom,cp_camera_preview", VMMEM_READ)) return -ENODEV;
  }
  return vmmem->LendDmabuf(fd, perms);
}

}  // namespace

int Allocator::AllocateMem(AllocData *data, uint64_t usage, int format) {
  static BufferAllocator heaps;
  data->uncached = UseUncached(format, usage);
  const char *heap = data->uncached ? "qcom,system-uncached" : "qcom,system";
  const bool protected_buffer = usage & GRALLOC_USAGE_PROTECTED;
  const bool lend = protected_buffer &&
                    (usage & (GRALLOC_USAGE_PRIVATE_SECURE_DISPLAY | BufferUsage::CAMERA_OUTPUT));

  if (lend) {
    heap = "qcom,display";
  } else if (protected_buffer) {
    heap = (usage & GRALLOC_USAGE_PRIVATE_CDSP) ? "qcom,secure-cdsp" : "qcom,secure-pixel";
  } else if (usage & GRALLOC_USAGE_PRIVATE_SECURE_DISPLAY) {
    heap = "qcom,demura";
    constexpr unsigned int alignment = 2 * 1024 * 1024;
    if (data->size > std::numeric_limits<unsigned int>::max() - (alignment - 1)) return -EOVERFLOW;
    data->size = (data->size + alignment - 1) & ~(alignment - 1);
  } else if (usage & BufferUsage::SENSOR_DIRECT_DATA) {
    heap = use_system_heap_for_sensors_ ? "qcom,system" : "qcom,adsp";
  }

  int result = heaps.Alloc(heap, data->size);
  if (result < 0) {
    ALOGE("DMA heap %s allocation of %u bytes failed: %d", heap, data->size, result);
    return result;
  }
  android::base::unique_fd fd(result);
  if (lend) {
    result = LendDisplayBuffer(fd.get(), usage);
    if (result != 0) {
      ALOGE("Cannot lend protected display buffer: %d", result);
      return result < 0 ? result : -EIO;
    }
  }
  // The existing mapper uses this ABI flag for fd-backed buffers and DMA_BUF_IOCTL_SYNC.
  data->alloc_type = private_handle_t::PRIV_FLAGS_USES_ION;
  if (protected_buffer) data->alloc_type |= private_handle_t::PRIV_FLAGS_SECURE_BUFFER;
  data->fd = fd.release();
  data->ion_handle = data->fd;
  return 0;
}

}  // namespace gralloc
