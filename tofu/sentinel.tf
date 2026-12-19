resource "proxmox_virtual_environment_container" "sentinel" {
  description = "Infrastructure monitoring - managed by OpenTofu"

  node_name = var.proxmox_node
  vm_id     = var.sentinel_vm_id
  pool_id   = var.proxmox_pool

  unprivileged  = true
  started       = true
  start_on_boot = true

  tags = ["opentofu", "monitoring"]

  cpu {
    cores = 1
  }

  memory {
    dedicated = 1024
    swap      = 512
  }

  disk {
    datastore_id = var.proxmox_datastore
    size         = 8
  }

  operating_system {
    template_file_id = var.debian_template
    type             = "debian"
  }

  initialization {
    hostname = "sentinel"

    ip_config {
      ipv4 {
        address = "dhcp"
      }
    }

    user_account {
      keys = [
        trimspace(file(pathexpand(var.ssh_public_key_path)))
      ]
    }
  }

  network_interface {
    name        = "eth0"
    bridge      = var.proxmox_bridge
    mac_address = "BC:24:11:47:DB:B8"
  }

  features {
    nesting = true
  }
}
