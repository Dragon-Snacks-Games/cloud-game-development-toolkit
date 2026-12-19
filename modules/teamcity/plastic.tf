# Look up the PlasticSCM secret's metadata only. ECS resolves the value at task
# start, so reading the secret version here would only copy the plaintext
# credentials into Terraform state.
data "aws_secretsmanager_secret" "plastic_user" {
  arn  = startswith(var.plastic_user_secret_id, "arn:") ? var.plastic_user_secret_id : null
  name = startswith(var.plastic_user_secret_id, "arn:") ? null : var.plastic_user_secret_id
}

# Local values for PlasticSCM environment variables
locals {
  plastic_secrets = [
    {
      name      = "PLASTIC_USER"
      valueFrom = "${data.aws_secretsmanager_secret.plastic_user.arn}:username::"
    },
    {
      name      = "PLASTIC_PASS"
      valueFrom = "${data.aws_secretsmanager_secret.plastic_user.arn}:password::"
    }
  ]

  plastic_env = [
    {
      name  = "PLASTIC_SERVER"
      value = var.plastic_server_url
    }
  ]
}