# connect to a system instance of qemu-kvm hypervisor
if command -v qemu-system-x86_64 >/dev/null; then
  export LIBVIRT_DEFAULT_URI='qemu:///system'
fi

