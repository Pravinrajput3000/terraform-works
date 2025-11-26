variable "aws_region" {
  description = "Cloud Provider Name"
  type = string
  default = "ap-south-1"
}

variable "instance_type" {
  description = "EC2-instance type"
  type = string
  default = "t3.small"
}

variable "ami" {
  description = "ami value"
  type = string
  default = "m7i-flex.large"
}

variable "ssh_key_name" {
  description = "ssh key value"
  type = string
  default = "Docker-Host.ppk"
}

variable "tags" {
   description = "Map of tags to apply to resources"
   type = map(string) 
   default = { Project = "ec2-monitoring" } 
}

variable "vpc_cidr" {
  description = "VPC IP group"
  default = "10.0.0.0/16"
  
}

variable "av_zone" {
  type    = list(string)
  default = ["ap-south-1a", "ap-south-1b", "ap-south-1c"]
  
}