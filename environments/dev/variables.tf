variable "private_subnets" {
  description = "Private subnets, one per availability zone."

  type = map(object({
    cidr  = string
    az_id = string
  }))

  default = {
    az1 = { cidr = "10.10.0.0/24", az_id = "use1-az1" }
    az2 = { cidr = "10.10.1.0/24", az_id = "use1-az2" }
  }
}