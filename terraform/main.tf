# ---------------------------------------------------------------------------
# Look up existing things in the account (data sources: read-only)
# ---------------------------------------------------------------------------

# The default VPC that every AWS account has in each region
data "aws_vpc" "default" {
  default = true
}

# Latest Amazon Linux 2023 AMI (x86_64), published by Amazon
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# ---------------------------------------------------------------------------
# Resources Terraform creates and manages
# ---------------------------------------------------------------------------

# Firewall rules: allow HTTP in from anywhere, allow all traffic out
resource "aws_security_group" "web" {
  name        = "${var.student_name}-lab147-web-sg"
  description = "Allow HTTP to the lab 147 web server"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "HTTP from anywhere"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "All outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.student_name}-lab147-web-sg"
  }
}

# The Linux VM. It installs Apache on first boot and publishes a small web page.
resource "aws_instance" "web" {
  ami                         = data.aws_ami.amazon_linux.id
  instance_type               = var.instance_type
  vpc_security_group_ids      = [aws_security_group.web.id]
  associate_public_ip_address = true

  user_data = templatefile("${path.module}/user_data.sh.tftpl", {
    student_name = var.student_name
    page_message = var.page_message
  })

  # If the web page content changes, replace the VM so the new page is served.
  # (user_data only runs on first boot.)
  user_data_replace_on_change = true

  tags = {
    Name = "${var.student_name}-lab147-web"
  }
}
