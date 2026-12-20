module "archive" {
  source = "./modules/debian_vm"

  name         = "archive"
  vm_id        = 115
  node_name    = var.proxmox_node
  pool_id      = var.proxmox_pool
  datastore_id = var.proxmox_datastore
  bridge       = var.proxmox_bridge

  image_id = "local:import/debian-13-generic-amd64-20261217-2695-ls-r3.qcow2"

  mac_address    = "BC:24:11:64:74:C4"
  ssh_public_key = trimspace(file(pathexpand(var.ssh_public_key_path)))

  cores     = 2
  memory_mb = 2048
  disk_gb   = 32

  tags = ["archive", "kiwix"]
}
