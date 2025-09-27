variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "aws_region_az" {
  description = "A specific Availability Zone in the AWS region (e.g., us-east-1a)"
  type        = string
  default     = "us-east-1a"
}

variable "app_name" {
  description = "Base name for the application resources"
  type        = string
  default     = "clo835-assignment1"
}

variable "key_pair_name" {
  description = "Name of the EC2 Key Pair to use"
  type        = string
  default     = "my-clo835-key"
}