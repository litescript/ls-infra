resource "proxmox_virtual_environment_container" "gif_maker" {
  description = "Family GIF Maker - managed by OpenTofu"

  node_name = var.proxmox_node
  vm_id     = 113
  pool_id   = var.proxmox_pool

  unprivileged  = true
  started       = true
  start_on_boot = true

  tags = ["opentofu", "debian", "media"]

  cpu {
    cores = 2
  }

  memory {
    dedicated = 4096
    swap      = 1024
  }

  disk {
    datastore_id = var.proxmox_datastore
    size         = 16
  }

  operating_system {
    template_file_id = var.debian_template
    type             = "debian"
  }

  initialization {
    hostname = "gif-maker"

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
    mac_address = "BC:24:11:4A:83:87"
    firewall    = true
  }

  features {
    nesting = false
  }

  # Host bind mounts and startup guards are managed by Ansible.
  lifecycle {
    ignore_changes = [
      hook_script_file_id,
      mount_point,
    ]
  }
}
