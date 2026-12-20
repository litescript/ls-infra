module "qbittorrent" {
  source = "./modules/debian_vm"

  name         = "qbittorrent"
  vm_id        = 114
  node_name    = var.proxmox_node
  pool_id      = var.proxmox_pool
  datastore_id = var.proxmox_datastore
  bridge       = var.proxmox_bridge

  image_id = "local:import/debian-13-generic-amd64-20261217-2695-ls-r3.qcow2"

  mac_address    = "BC:24:11:D3:D9:84"
  ssh_public_key = trimspace(file(pathexpand(var.ssh_public_key_path)))
  network_mtu    = 1400

  cores     = 2
  memory_mb = 4096
  disk_gb   = 64

  additional_disks = [
    {
      interface = "scsi1"
      size      = 500
      backup    = false
    }
  ]

  tags = ["torrent"]
}
