# VPC + subnet + IG + Route table + NAT
resource "aws_vpc" "eks_env" {
  cidr_block = var.vpc_cidr
  enable_dns_support = true
  enable_dns_hostnames = true
  tags = {
    Name = EKS_VPC
  }
  
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.eks_env
  tags = {
    Name = "eks-igw"
  }
}

resource "aws_subnet" "public" {
  count = 3
  vpc_id                  = aws_vpc.eks_vpc.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 4, count.index)
  availability_zone       = var.av_zone[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name                      = "eks-public-${count.index + 1}"
    "kubernetes.io/role/elb"  = "1"
  }
  
}

resource "aws_subnet" "private" {
  count                   = 3
  vpc_id                  = aws_vpc.eks_vpc.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 4, count.index + 3)
  availability_zone       = var.av_zone[count.index]
  map_public_ip_on_launch = false

  tags = {
    Name                            = "eks-private-${count.index + 1}"
    "kubernetes.io/role/internal-elb" = "1"
  }
}
resource "aws_eip" "nat_eip" {
  count = 3
  #vpc = true
}

resource "aws_nat_gateway" "nat" {
  count = 3
  allocation_id = aws_eip.nat_eip[count.index].id
  subnet_id = aws_subnet.public[count.index].id
  tags = {
    Name = "eks-nat-${count.index + 1}"
  }
}
resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.eks_vpc.id

  tags = {
    Name = "eks-public-rt"
  }
}

resource "aws_route" "public_internet_route" {
  route_table_id         = aws_route_table.public_rt.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.igw.id
}

resource "aws_route_table_association" "public_assoc" {
  count          = 3
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public_rt.id
}

resource "aws_route_table" "private_rt" {
  count  = 3
  vpc_id = aws_vpc.eks_vpc.id

  tags = {
    Name = "eks-private-rt-${count.index + 1}"
  }
}

resource "aws_route" "private_nat_route" {
  count                  = 3
  route_table_id         = aws_route_table.private_rt[count.index].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.nat[count.index].id
}

resource "aws_route_table_association" "private_assoc" {
  count          = 3
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private_rt[count.index].id
}

resource "aws_eks_cluster" "eks" {
  name     = "my-eks-cluster"
  role_arn = aws_iam_role.eks_cluster_role.arn

  version = "1.30"

  vpc_config {
    subnet_ids = aws_subnet.private[*].id     # EKS nodes run in private subnets

    endpoint_public_access  = true            # Public endpoint ON
    endpoint_private_access = true            # Private endpoint ON

    public_access_cidrs = ["0.0.0.0/0"]       # Restrict later for security
  }

  enabled_cluster_log_types = [
    "api",
    "audit",
    "authenticator",
    "controllerManager",
    "scheduler"
  ]

  depends_on = [
    aws_iam_role.eks_cluster_role,
    aws_iam_role_policy_attachment.eks_cluster_attach1
  ]

  tags = {
    Name = "my-eks-cluster"
  }
}

resource "aws_eks_node_group" "nodegroup" {
  cluster_name    = aws_eks_cluster.eks.name
  node_group_name = "eks-nodegroup"
  node_role_arn   = aws_iam_role.eks_node_role.arn

  subnet_ids = aws_subnet.private[*].id   # Run nodes in private subnets only

  instance_types = ["t3.medium"]           # Recommended minimum

  scaling_config {
    desired_size = 2
    max_size     = 4
    min_size     = 1
  }

  disk_size = 20  # Worker node disk in GB

  ami_type = "AL2_x86_64"         # Amazon Linux 2 (default)
  # ami_type = "BOTTLEROCKET_x86_64"  # (Optional) Bottlerocket

  update_config {
    max_unavailable = 1
  }

  depends_on = [
    aws_eks_cluster.eks,
    aws_iam_role.eks_node_role,
    aws_iam_role_policy_attachment.worker_node_policy,
    aws_iam_role_policy_attachment.worker_ecr_policy,
    aws_iam_role_policy_attachment.worker_cni_policy
  ]

  tags = {
    Name = "eks-nodegroup"
  }
}