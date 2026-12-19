variable "name" {
  type = string
}

variable "vm_id" {
  type = number
}

variable "node_name" {
  type = string
}

variable "pool_id" {
  type = string
}

variable "datastore_id" {
  type = string
}

variable "image_id" {
  type = string
}

variable "bridge" {
  type = string
}

variable "mac_address" {
  type = string
}

variable "ssh_public_key" {
  type = string
}

variable "username" {
  type    = string
  default = "litescript"
}

variable "cores" {
  type    = number
  default = 2
}

variable "memory_mb" {
  type    = number
  default = 2048
}

variable "disk_gb" {
  type    = number
  default = 32
}

variable "on_boot" {
  type    = bool
  default = true
}

variable "started" {
  type    = bool
  default = true
}

variable "gpu_mapping" {
  type    = string
  default = null
}

variable "tags" {
  type    = list(string)
  default = []
}
