# Lets GitHub Actions sign in to AWS with short-lived credentials, so no AWS
# access keys are stored in GitHub.
#
#   plan role         pull requests and main, read-only
#   deploy-<env> role only jobs that run in that GitHub environment

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

locals {
  plan_subjects = [
    "${var.github_subject_prefix}:pull_request",
    "${var.github_subject_prefix}:ref:refs/heads/main",
  ]
}

# --- Who can use each role ---------------------------------------------------

data "aws_iam_policy_document" "plan_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = local.plan_subjects
    }
  }
}

data "aws_iam_policy_document" "deploy_trust" {
  for_each = var.environments

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["${var.github_subject_prefix}:environment:${each.key}"]
    }
  }
}

# --- What the plan role can do -----------------------------------------------

data "aws_iam_policy_document" "plan" {
  statement {
    sid       = "ReadNetwork"
    actions   = ["ec2:Describe*", "ec2:GetManagedPrefixListEntries"]
    resources = ["*"]
  }

  statement {
    sid       = "ListEnvironmentState"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.state.arn]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["environments/*", "env:/*"] # env:/ is where Terraform looks for workspaces
    }
  }

  # Read-only, so pull request plans must use -lock=false.
  statement {
    sid       = "ReadEnvironmentState"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.state.arn}/environments/*"]
  }
}

# --- What each deploy role can do --------------------------------------------

data "aws_iam_policy_document" "deploy" {
  for_each = var.environments

  statement {
    sid       = "ListOwnState"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.state.arn]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["environments/${each.key}/*", "env:/*"]
    }
  }

  statement {
    sid       = "WriteOwnState"
    actions   = ["s3:GetObject", "s3:PutObject"]
    resources = ["${aws_s3_bucket.state.arn}/environments/${each.key}/*"]
  }

  # Terraform removes its lock file when it finishes. It can't delete the state.
  statement {
    sid       = "ReleaseOwnLock"
    actions   = ["s3:DeleteObject"]
    resources = ["${aws_s3_bucket.state.arn}/environments/${each.key}/*.tflock"]
  }

  statement {
    sid       = "ReadNetwork"
    actions   = ["ec2:Describe*", "ec2:GetManagedPrefixListEntries"]
    resources = ["*"]
  }

  # Only actions for resources with no hourly charge. NAT gateways, transit
  # gateways, VPNs, Elastic IPs and EC2 instances are left out on purpose.
  statement {
    sid = "ManageFreeNetworkResources"
    actions = [
      "ec2:AssociateRouteTable",
      "ec2:AttachInternetGateway",
      "ec2:AuthorizeSecurityGroupEgress",
      "ec2:AuthorizeSecurityGroupIngress",
      "ec2:CreateInternetGateway",
      "ec2:CreateNetworkAcl",
      "ec2:CreateNetworkAclEntry",
      "ec2:CreateRoute",
      "ec2:CreateRouteTable",
      "ec2:CreateSecurityGroup",
      "ec2:CreateSubnet",
      "ec2:CreateTags",
      "ec2:CreateVpc",
      "ec2:DeleteInternetGateway",
      "ec2:DeleteNetworkAcl",
      "ec2:DeleteNetworkAclEntry",
      "ec2:DeleteRoute",
      "ec2:DeleteRouteTable",
      "ec2:DeleteSecurityGroup",
      "ec2:DeleteSubnet",
      "ec2:DeleteTags",
      "ec2:DeleteVpc",
      "ec2:DeleteVpcEndpoints",
      "ec2:DetachInternetGateway",
      "ec2:DisassociateRouteTable",
      "ec2:ModifySecurityGroupRules",
      "ec2:ModifySubnetAttribute",
      "ec2:ModifyVpcAttribute",
      "ec2:ModifyVpcEndpoint",
      "ec2:ReplaceNetworkAclAssociation",
      "ec2:ReplaceNetworkAclEntry",
      "ec2:ReplaceRoute",
      "ec2:ReplaceRouteTableAssociation",
      "ec2:RevokeSecurityGroupEgress",
      "ec2:RevokeSecurityGroupIngress",
      "ec2:UpdateSecurityGroupRuleDescriptionsEgress",
      "ec2:UpdateSecurityGroupRuleDescriptionsIngress",
    ]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.aws_region]
    }
  }

  # Gateway endpoints attach to a VPC and its route tables. Interface endpoints,
  # which bill hourly, also need subnets, and those aren't allowed here.
  statement {
    sid     = "CreateGatewayEndpoints"
    actions = ["ec2:CreateVpcEndpoint"]
    resources = [
      "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.current.account_id}:vpc/*",
      "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.current.account_id}:route-table/*",
    ]
  }

  statement {
    sid       = "GatewayEndpointServices"
    actions   = ["ec2:CreateVpcEndpoint"]
    resources = ["arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.current.account_id}:vpc-endpoint/*"]

    condition {
      test     = "StringEquals"
      variable = "ec2:VpceServiceName"
      values = [
        "com.amazonaws.${var.aws_region}.s3",
        "com.amazonaws.${var.aws_region}.dynamodb",
      ]
    }
  }

  # Blocks changes to anything tagged for a different environment. This is the
  # main guard between environments, because they share one AWS account.
  # Resources with no Environment tag are not covered.
  statement {
    sid         = "DenyOtherEnvironments"
    effect      = "Deny"
    not_actions = ["ec2:Describe*", "ec2:Get*", "s3:*", "sts:*"]
    resources   = ["*"]

    condition {
      test     = "Null"
      variable = "aws:ResourceTag/Environment"
      values   = ["false"]
    }

    condition {
      test     = "StringNotEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }
  }
}

# --- Roles -------------------------------------------------------------------

resource "aws_iam_role" "plan" {
  name               = "github-${var.project}-plan"
  description        = "Read-only Terraform plans from GitHub Actions"
  assume_role_policy = data.aws_iam_policy_document.plan_trust.json
}

resource "aws_iam_role_policy" "plan" {
  name   = "plan"
  role   = aws_iam_role.plan.id
  policy = data.aws_iam_policy_document.plan.json
}

resource "aws_iam_role" "deploy" {
  for_each = var.environments

  name               = "github-${var.project}-deploy-${each.key}"
  description        = "Terraform deployments to ${each.key} from GitHub Actions"
  assume_role_policy = data.aws_iam_policy_document.deploy_trust[each.key].json
}

resource "aws_iam_role_policy" "deploy" {
  for_each = var.environments

  name   = "deploy"
  role   = aws_iam_role.deploy[each.key].id
  policy = data.aws_iam_policy_document.deploy[each.key].json
}
