output "sentinel_ipv4" {
  description = "Sentinel's IPv4 address"
  value       = proxmox_virtual_environment_container.sentinel.ipv4["eth0"]
}

output "sentinel_mac" {
  description = "Sentinel's MAC address"
  value       = proxmox_virtual_environment_container.sentinel.network_interface[0].mac_address
}

output "plex_vm_id" {
  value = module.plex.vm_id
}

output "plex_name" {
  value = module.plex.name
}

output "plex_mac" {
  value = module.plex.mac_address
}

output "tailscale_exit_vm_id" {
  value = module.tailscale_exit.vm_id
}

output "tailscale_exit_name" {
  value = module.tailscale_exit.name
}

output "tailscale_exit_mac" {
  value = module.tailscale_exit.mac_address
}
