# Sapphire kernel prebuilts

These matching kernel, module, and DTB/DTBO prebuilts come from Angelpro09xd's
`device_xiaomi_sapphire-kernel` tree at commit `41b7580`:

https://github.com/The-Angel-Place-Sapphire/device_xiaomi_sapphire-kernel

The kernel identifies as `5.15.194-android13-8-FirstKernel`. The DTB image is
the ordered concatenation of the six `dtbs/*_sapphire.dtb` files. `dtbo.img`
contains the raw DTBO table from the reference partition image, without its
partition padding/footer; the Android build applies this device's AVB footer.
The three Xiaomi touch modules are also installed in the vendor ramdisk so the
recovery load list can resolve them.
