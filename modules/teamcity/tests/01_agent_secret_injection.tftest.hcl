mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
  mock_data "aws_region" {
    defaults = {
      region = "us-east-2"
    }
  }
  mock_data "aws_secretsmanager_secret" {
    defaults = {
      arn = "arn:aws:secretsmanager:us-east-2:123456789012:secret:plastic-user-AbCdEf"
    }
  }
  mock_data "aws_vpc" {
    defaults = {
      cidr_block = "10.0.0.0/16"
    }
  }
  mock_resource "aws_iam_policy" {
    defaults = {
      arn = "arn:aws:iam::123456789012:policy/mock-policy"
    }
  }
  mock_resource "aws_service_discovery_http_namespace" {
    defaults = {
      arn = "arn:aws:servicediscovery:us-east-2:123456789012:namespace/ns-mock"
    }
  }
  mock_resource "aws_rds_cluster" {
    defaults = {
      master_user_secret = [{
        secret_arn    = "arn:aws:secretsmanager:us-east-2:123456789012:secret:rds-AbCdEf"
        kms_key_id    = "mock"
        secret_status = "active"
      }]
    }
  }
  mock_resource "aws_lb" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-2:123456789012:loadbalancer/app/mock/0123456789abcdef"
    }
  }
  mock_resource "aws_lb_target_group" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-2:123456789012:targetgroup/mock/0123456789abcdef"
    }
  }
  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/mock-role"
    }
  }
}

variables {
  vpc_id                 = "vpc-12345678"
  service_subnets        = ["subnet-12345678"]
  alb_subnets            = ["subnet-12345678"]
  alb_certificate_arn    = "arn:aws:acm:us-east-2:123456789012:certificate/mock"
  plastic_server_url     = "123@cloud"
  plastic_user_secret_id = "plastic-user"
  steam_ssfn_secret_id   = "steam-ssfn"
}

run "defaults_keep_existing_injection" {
  command = apply

  variables {
    build_farm_config = {
      "legacy" = { image = "agent", cpu = 512, memory = 1024, desired_count = 0 }
    }
  }

  assert {
    condition = toset([
      for s in jsondecode(aws_ecs_task_definition.teamcity_agent["legacy"].container_definitions)[0].secrets : s.name
    ]) == toset(["PLASTIC_USER", "PLASTIC_PASS", "STEAM_SSFN_CONTENT"])
    error_message = "Agents without steam_auth/plastic_auth must keep receiving Plastic and Steam secrets."
  }

  assert {
    condition     = contains([for s in jsondecode(aws_ecs_task_definition.teamcity_task_definition.container_definitions)[0].secrets : s.name], "STEAM_SSFN_CONTENT")
    error_message = "Server must keep STEAM_SSFN_CONTENT by default."
  }

  assert {
    condition     = length(aws_iam_role.teamcity_agent_dedicated_role) == 0
    error_message = "No dedicated agent roles should be created by default."
  }
}

run "secrets_referenced_by_arn_only" {
  command = apply

  variables {
    build_farm_config = {
      "legacy" = { image = "agent", cpu = 512, memory = 1024, desired_count = 0 }
    }
  }

  # The mock only covers aws_secretsmanager_secret, so these ARNs only match if
  # the module looks up secret metadata rather than reading secret values into state.
  assert {
    condition = {
      for s in jsondecode(aws_ecs_task_definition.teamcity_task_definition.container_definitions)[0].secrets : s.name => s.valueFrom
      if s.name != "TEAMCITY_DB_PASSWORD"
      } == {
      PLASTIC_USER       = "arn:aws:secretsmanager:us-east-2:123456789012:secret:plastic-user-AbCdEf:username::"
      PLASTIC_PASS       = "arn:aws:secretsmanager:us-east-2:123456789012:secret:plastic-user-AbCdEf:password::"
      STEAM_SSFN_CONTENT = "arn:aws:secretsmanager:us-east-2:123456789012:secret:plastic-user-AbCdEf"
    }
    error_message = "Server secrets must reference the Secrets Manager secret ARNs."
  }
}

run "opt_out_isolates_secrets" {
  command = apply

  override_resource {
    target = aws_iam_role.teamcity_agent_dedicated_role
    values = {
      arn = "arn:aws:iam::123456789012:role/teamcity-agent-steam-deploy-task-role"
    }
  }

  variables {
    server_steam_auth = false
    build_farm_config = {
      "general" = {
        image      = "agent", cpu = 512, memory = 1024, desired_count = 0
        steam_auth = false, plastic_auth = false
      }
      "steam-deploy" = {
        image                 = "agent", cpu = 512, memory = 1024, desired_count = 0
        steam_auth            = true, plastic_auth = false
        create_task_role      = true
        task_role_policy_arns = { extra = "arn:aws:iam::123456789012:policy/steam-deploy-extra" }
      }
    }
  }

  assert {
    condition     = length(jsondecode(aws_ecs_task_definition.teamcity_agent["general"].container_definitions)[0].secrets) == 0
    error_message = "General agents that opt out must not receive any Plastic or Steam secrets."
  }

  assert {
    condition     = !contains([for e in jsondecode(aws_ecs_task_definition.teamcity_agent["general"].container_definitions)[0].environment : e.name], "PLASTIC_SERVER")
    error_message = "General agents that opt out of plastic_auth must not receive PLASTIC_SERVER."
  }

  assert {
    condition = [
      for s in jsondecode(aws_ecs_task_definition.teamcity_agent["steam-deploy"].container_definitions)[0].secrets : s.name
    ] == ["STEAM_SSFN_CONTENT"]
    error_message = "The Steam deploy agent must receive only STEAM_SSFN_CONTENT."
  }

  assert {
    condition     = !contains([for s in jsondecode(aws_ecs_task_definition.teamcity_task_definition.container_definitions)[0].secrets : s.name], "STEAM_SSFN_CONTENT")
    error_message = "Server must not receive STEAM_SSFN_CONTENT when server_steam_auth = false."
  }

  assert {
    condition     = length(aws_iam_role_policy_attachment.teamcity_task_execution_server_steam_secrets_policy) == 0
    error_message = "Server execution role must lose Steam secret access when server_steam_auth = false."
  }

  assert {
    condition     = length(aws_iam_role_policy_attachment.teamcity_agent_task_execution_plastic_secrets_policy) == 0
    error_message = "Agent execution role must lose Plastic secret access when no agent uses plastic_auth."
  }

  assert {
    condition     = aws_iam_role.teamcity_agent_dedicated_role["steam-deploy"].name == "teamcity-agent-steam-deploy-task-role"
    error_message = "create_task_role must create a dedicated role for the agent."
  }

  assert {
    condition     = contains(data.aws_iam_policy_document.teamcity_ecs_plugin_policy.statement[1].resources, "arn:aws:iam::123456789012:role/teamcity-agent-steam-deploy-task-role")
    error_message = "The ECS plugin must be allowed to pass the dedicated agent task role."
  }

  assert {
    condition     = aws_ecs_task_definition.teamcity_agent["general"].task_role_arn == aws_iam_role.teamcity_agent_default_role.arn
    error_message = "Agents without a dedicated role must use the shared default role."
  }

  assert {
    condition     = aws_iam_role_policy_attachment.teamcity_agent_dedicated_role_extra_policies["steam-deploy/extra"].policy_arn == "arn:aws:iam::123456789012:policy/steam-deploy-extra"
    error_message = "task_role_policy_arns must attach to the dedicated role."
  }
}

run "rejects_conflicting_role_settings" {
  command = plan

  variables {
    build_farm_config = {
      "bad" = {
        image            = "agent", cpu = 512, memory = 1024, desired_count = 0
        create_task_role = true, task_role_arn = "arn:aws:iam::123456789012:role/existing"
      }
    }
  }

  expect_failures = [var.build_farm_config]
}

run "rejects_duplicate_policy_arns" {
  command = plan

  variables {
    build_farm_config = {
      "dup" = {
        image            = "agent", cpu = 512, memory = 1024, desired_count = 0
        create_task_role = true
        task_role_policy_arns = {
          a = "arn:aws:iam::123456789012:policy/same"
          b = "arn:aws:iam::123456789012:policy/same"
        }
      }
    }
  }

  expect_failures = [var.build_farm_config]
}
