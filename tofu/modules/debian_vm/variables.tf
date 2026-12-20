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

variable "network_mtu" {
  type    = number
  default = null

  validation {
    condition = var.network_mtu == null ? true : (
      var.network_mtu >= 1280 &&
      var.network_mtu <= 65535 &&
      floor(var.network_mtu) == var.network_mtu
    )

    error_message = "Network MTU must be null or a whole number between 1280 and 65535."
  }
}

variable "additional_disks" {
  type = list(object({
    interface = string
    size      = number
    backup    = optional(bool, true)
    discard   = optional(string, "on")
    iothread  = optional(bool, true)
    ssd       = optional(bool, true)
  }))

  default = []

  validation {
    condition = alltrue([
      for disk in var.additional_disks :
      can(regex("^scsi([1-9]|[12][0-9]|30)$", disk.interface))
    ])

    error_message = "Additional disks must use interfaces scsi1 through scsi30."
  }

  validation {
    condition = length(distinct([
      for disk in var.additional_disks : disk.interface
    ])) == length(var.additional_disks)

    error_message = "Additional disk interfaces must be unique."
  }

  validation {
    condition = alltrue([
      for disk in var.additional_disks :
      disk.size > 0 && floor(disk.size) == disk.size
    ])

    error_message = "Additional disk sizes must be positive whole numbers in GiB."
  }
}
