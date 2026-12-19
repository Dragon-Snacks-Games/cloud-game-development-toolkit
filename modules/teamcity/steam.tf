# Look up an existing Steam SSFN secret's metadata if provided. The secret should
# contain the entire contents of config.vdf as the SecretString; ECS resolves it
# at task start, so its value is never read into Terraform state.
data "aws_secretsmanager_secret" "steam_ssfn" {
  count = var.steam_ssfn_secret_id != null ? 1 : 0
  arn   = startswith(var.steam_ssfn_secret_id, "arn:") ? var.steam_ssfn_secret_id : null
  name  = startswith(var.steam_ssfn_secret_id, "arn:") ? null : var.steam_ssfn_secret_id
}


# Resource to create a new (empty) Secrets Manager secret for Steam SSFN
# The secret's value must be manually set in AWS Secrets Manager after creation.
resource "aws_secretsmanager_secret" "steam_ssfn" {
  count       = var.create_steam_auth ? 1 : 0
  name        = local.steam_ssfn_secret_name
  description = "Steam SSFN data for TeamCity (value must be manually set after creation)"
  tags        = local.tags

  # Add lifecycle rule to prevent accidental deletion of a non-empty secret
  lifecycle {
    prevent_destroy = true
  }
}

