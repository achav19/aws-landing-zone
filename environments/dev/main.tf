locals {
  environment = "dev"
  aws_region  = "us-east-1"
  name        = "lz-dev"
}

# Naming: tag each resource with Name = "${local.name}-something".
# The Environment tag is added automatically by default_tags in versions.tf.

# TODO 1: the VPC
#   type: aws_vpc, name: this
#   range 10.10.0.0/16, DNS support and DNS hostnames both on
resource "aws_vpc" "adam_lab_vpc" {
  cidr_block                           = "10.10.0.0/16"
  enable_dns_hostnames                 = "true"
  enable_dns_support                   = "true"
  enable_network_address_usage_metrics = "true"

  tags = { Name = "${local.name}-vpc" }
}

# TODO 2: private subnet in zone a
#   type: aws_subnet, name: private_a
#   range 10.10.0.0/20, in us-east-1a, inside the VPC above
#resource "aws_subnet" "adam_lab_subnet1" {
#  vpc_id               = aws_vpc.adam_lab_vpc.id
#  cidr_block           = "10.10.0.0/24"
#  availability_zone_id = "use1-az1"
#
#  tags = { Name = "${local.name}-private-az1" }
#}
#
#resource "aws_subnet" "adam_lab_subnet2" {
#  vpc_id               = aws_vpc.adam_lab_vpc.id
#  cidr_block           = "10.10.1.0/24"
#  availability_zone_id = "use1-az2"
#
#  tags = { Name = "${local.name}-private-az2" }
#}

resource "aws_subnet" "private" {
  for_each = var.private_subnets

  vpc_id               = aws_vpc.adam_lab_vpc.id
  cidr_block           = each.value.cidr
  availability_zone_id = each.value.az_id

  tags = { Name = "${local.name}-private-${each.key}" }
}

moved {
  from = aws_subnet.adam_lab_subnet1
  to   = aws_subnet.private["az1"]
}

moved {
  from = aws_subnet.adam_lab_subnet2
  to   = aws_subnet.private["az2"]
}

# TODO 3: private route table
#   type: aws_route_table, name: private
#   no routes yet, just inside the VPC
resource "aws_route_table" "rt_adam_lab_subnet1" {
  vpc_id = aws_vpc.adam_lab_vpc.id

  tags = {
    Name = "${local.name}-rtb-private-az1"
  }
}
resource "aws_route_table" "rt_adam_lab_subnet2" {
  vpc_id = aws_vpc.adam_lab_vpc.id

  tags = {
    Name = "${local.name}-rtb-private-az2"
  }
}

# TODO 4: connect the subnet to the route table
#   type: aws_route_table_association, name: private_a
resource "aws_route_table_association" "adam_lab_rtb_association" {
  subnet_id      = aws_subnet.private["az1"].id
  route_table_id = aws_route_table.rt_adam_lab_subnet1.id
}

resource "aws_route_table_association" "adam_lab_rtb_association2" {
  subnet_id      = aws_subnet.private["az2"].id
  route_table_id = aws_route_table.rt_adam_lab_subnet2.id
}