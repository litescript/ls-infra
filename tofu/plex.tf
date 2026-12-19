module "plex" {
  source = "./modules/debian_vm"

  name         = "plex"
  vm_id        = 104
  node_name    = var.proxmox_node
  pool_id      = var.proxmox_pool
  datastore_id = var.proxmox_datastore
  bridge       = var.proxmox_bridge

  image_id = "local:import/debian-13-generic-amd64-20261217-2695.qcow2"

  mac_address    = "BC:24:11:0E:ED:60"
  ssh_public_key = trimspace(file(pathexpand(var.ssh_public_key_path)))

  cores     = 4
  memory_mb = 20480
  disk_gb   = 96

  gpu_mapping = "plex-gpu"

  tags = ["media", "gpu"]
}
