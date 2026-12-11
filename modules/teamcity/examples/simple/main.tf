variable "plastic_server_url" {
  type        = string
  description = "PlasticSCM server URL"
}

module "teamcity" {
  source              = "../../"
  vpc_id              = aws_vpc.teamcity_vpc.id
  service_subnets     = aws_subnet.private_subnets[*].id
  alb_subnets         = aws_subnet.public_subnets[*].id
  alb_certificate_arn = aws_acm_certificate.teamcity.arn
  plastic_server_url  = var.plastic_server_url

  build_farm_config = {
    "teamcity-simple" = {
      image         = "jetbrains/teamcity-agent"
      cpu           = 256
      memory        = 512
      desired_count = 3
    }
  }
}
