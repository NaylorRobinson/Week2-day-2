# ─────────────────────────────────────────────
# Provider
# ─────────────────────────────────────────────
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# ─────────────────────────────────────────────
# Default VPC (creates one if it doesn't exist)
# ─────────────────────────────────────────────
resource "aws_default_vpc" "default" {
  tags = {
    Name = "Default VPC"
  }
}

# ─────────────────────────────────────────────
# Security Group
# ─────────────────────────────────────────────
resource "aws_security_group" "project_sg" {
  name        = "project-sg"
  description = "Allow SSH, HTTP, HTTPS, and SMTP inbound traffic"
  vpc_id      = aws_default_vpc.default.id

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "SMTP"
    from_port   = 25
    to_port     = 25
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "project-sg"
  }
}

# ─────────────────────────────────────────────
# Latest Ubuntu 22.04 LTS AMI
# ─────────────────────────────────────────────
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# ─────────────────────────────────────────────
# EC2 Instance
# ─────────────────────────────────────────────
resource "aws_instance" "project_ec2" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = "t2.micro"
  vpc_security_group_ids = [aws_security_group.project_sg.id]

  # Optional: uncomment and add your key pair name to enable SSH
  # key_name = "your-key-pair-name"

  user_data = base64encode(join("\n", [
    "#!/bin/bash",
    "set -e",
    "",
    "# 1. Create directory structure",
    "mkdir -p /home/ubuntu/project/src",
    "mkdir -p /home/ubuntu/project/docs",
    "touch /home/ubuntu/project/src/main.py",
    "touch /home/ubuntu/project/docs/README.md",
    "",
    "# 2. Set file permissions",
    "chmod 755 /home/ubuntu/project/src/main.py",
    "chmod 444 /home/ubuntu/project/docs/README.md",
    "",
    "# 3. Create and make run.sh executable",
    "echo '#!/bin/bash' > /home/ubuntu/project/src/run.sh",
    "echo 'echo \"Hello, World!\"' >> /home/ubuntu/project/src/run.sh",
    "chmod +x /home/ubuntu/project/src/run.sh",
    "",
    "# 4. Archive and compress",
    "cd /home/ubuntu",
    "tar -cvf project.tar project/",
    "gzip project.tar",
    "",
    "# 5. Add content to README.md",
    "chmod 644 /home/ubuntu/project/docs/README.md",
    "echo 'This is a sample project.' >> /home/ubuntu/project/docs/README.md",
    "chmod 444 /home/ubuntu/project/docs/README.md",
    "",
    "# Fix ownership",
    "chown -R ubuntu:ubuntu /home/ubuntu/project",
    "chown ubuntu:ubuntu /home/ubuntu/project.tar.gz",
    "",
    "# Install tree",
    "apt-get update -y && apt-get install -y tree",
  ]))

  tags = {
    Name = "project-ec2"
  }
}

# ─────────────────────────────────────────────
# Outputs
# ─────────────────────────────────────────────
output "instance_public_ip" {
  description = "Public IP of the EC2 instance"
  value       = aws_instance.project_ec2.public_ip
}

output "security_group_id" {
  description = "ID of the security group"
  value       = aws_security_group.project_sg.id
}
