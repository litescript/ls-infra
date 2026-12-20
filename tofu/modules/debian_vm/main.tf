resource "proxmox_virtual_environment_vm" "this" {
  name        = var.name
  description = "Managed by OpenTofu"
  node_name   = var.node_name
  vm_id       = var.vm_id
  pool_id     = var.pool_id

  bios          = "ovmf"
  machine       = "q35"
  scsi_hardware = "virtio-scsi-single"
  boot_order    = ["scsi0"]

  started = var.started
  on_boot = var.on_boot

  tags = sort(distinct(concat(["opentofu", "debian"], var.tags)))

  cpu {
    cores   = var.cores
    sockets = 1
    type    = "host"
  }

  memory {
    dedicated = var.memory_mb
    floating  = 0
  }

  efi_disk {
    datastore_id      = var.datastore_id
    type              = "4m"
    pre_enrolled_keys = false
  }

  disk {
    datastore_id = var.datastore_id
    import_from  = var.image_id
    interface    = "scsi0"
    size         = var.disk_gb
    discard      = "on"
    iothread     = true
    ssd          = true
    backup       = true
  }

  dynamic "disk" {
    for_each = var.additional_disks

    content {
      datastore_id = var.datastore_id
      interface    = disk.value.interface
      size         = disk.value.size
      backup       = disk.value.backup
      discard      = disk.value.discard
      iothread     = disk.value.iothread
      ssd          = disk.value.ssd
    }
  }

  network_device = [
    {
      bridge       = var.bridge
      model        = "virtio"
      mac_address  = var.mac_address
      firewall     = true
      enabled      = true
      disconnected = false
      mtu          = var.network_mtu
      queues       = null
      rate_limit   = null
      trunks       = null
      vlan_id      = null
    }
  ]

  initialization {
    datastore_id = var.datastore_id
    interface    = "ide2"

    ip_config {
      ipv4 {
        address = "dhcp"
      }
    }

    user_account {
      username = var.username
      keys     = [var.ssh_public_key]
    }
  }

  agent {
    enabled = true

    wait_for_ip {
      disabled = true
    }
  }

  operating_system {
    type = "l26"
  }

  serial_device {
    device = "socket"
  }

  vga {
    type = "std"
  }

  dynamic "hostpci" {
    for_each = var.gpu_mapping == null ? [] : [var.gpu_mapping]

    content {
      device  = "hostpci0"
      mapping = hostpci.value
      pcie    = true
      rombar  = true
      xvga    = false
    }
  }
}
