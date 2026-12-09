variable "aws_region" {
  description = "AWS region to deploy into. Set by the workflow (TF_VAR_aws_region)."
  type        = string
  default     = "us-east-1"
}

variable "student_name" {
  description = "Your name or username. Used in resource names and shown on the web page."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9-]{3,20}$", var.student_name))
    error_message = "student_name must be 3-20 characters: lowercase letters, numbers and hyphens only."
  }
}

variable "instance_type" {
  description = "EC2 instance type for the web server."
  type        = string
  default     = "t3.micro"
}

variable "page_message" {
  description = "A message shown on the web page. Change it to see GitHub Actions update your server."
  type        = string
  default     = "Hello from Terraform + GitHub Actions!"
}
