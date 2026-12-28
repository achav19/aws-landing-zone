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
  # Every EC2 network resource in this account and region starts with this.
  ec2_arn = "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.current.account_id}"

  create_in_vpc_actions = [
    "ec2:CreateInternetGateway",
    "ec2:CreateNetworkAcl",
    "ec2:CreateRouteTable",
    "ec2:CreateSecurityGroup",
    "ec2:CreateSubnet",
  ]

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

  # The next statements only permit changes to resources tagged for this
  # environment. Anything else, including untagged resources, is denied by default.
  #
  # Only resources with no hourly charge are listed. NAT gateways, transit
  # gateways, VPNs, Elastic IPs and EC2 instances are left out on purpose.

  # New VPCs must be tagged for this environment in the create request.
  statement {
    sid       = "CreateTaggedVpc"
    actions   = ["ec2:CreateVpc"]
    resources = ["${local.ec2_arn}:vpc/*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }
  }

  # So must everything created inside a VPC...
  statement {
    sid     = "CreateTaggedResources"
    actions = local.create_in_vpc_actions
    resources = [
      "${local.ec2_arn}:internet-gateway/*",
      "${local.ec2_arn}:network-acl/*",
      "${local.ec2_arn}:route-table/*",
      "${local.ec2_arn}:security-group/*",
      "${local.ec2_arn}:subnet/*",
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }
  }

  # ...and the VPC it goes into must already belong to this environment.
  statement {
    sid       = "CreateInOwnVpc"
    actions   = concat(local.create_in_vpc_actions, ["ec2:CreateVpcEndpoint"])
    resources = ["${local.ec2_arn}:vpc/*"]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }
  }

  # Change or delete only what is already tagged for this environment.
  statement {
    sid = "ChangeOwnResources"
    actions = [
      "ec2:AssociateRouteTable",
      "ec2:AttachInternetGateway",
      "ec2:AuthorizeSecurityGroupEgress",
      "ec2:AuthorizeSecurityGroupIngress",
      "ec2:CreateNetworkAclEntry",
      "ec2:CreateRoute",
      "ec2:DeleteInternetGateway",
      "ec2:DeleteNetworkAcl",
      "ec2:DeleteNetworkAclEntry",
      "ec2:DeleteRoute",
      "ec2:DeleteRouteTable",
      "ec2:DeleteSecurityGroup",
      "ec2:DeleteSubnet",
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
    resources = ["${local.ec2_arn}:*"]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }
  }

  # AWS also checks individual rules, which have no tags. This is safe because
  # the security group itself must pass the statement above too.
  statement {
    sid = "SecurityGroupRules"
    actions = [
      "ec2:AuthorizeSecurityGroupEgress",
      "ec2:AuthorizeSecurityGroupIngress",
      "ec2:ModifySecurityGroupRules",
    ]
    resources = ["${local.ec2_arn}:security-group-rule/*"]
  }

  # Gateway endpoints attach to a VPC and its route tables. Interface endpoints,
  # which bill hourly, also need subnets, and those aren't allowed here.
  statement {
    sid       = "GatewayEndpointRouteTables"
    actions   = ["ec2:CreateVpcEndpoint"]
    resources = ["${local.ec2_arn}:route-table/*"]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }
  }

  statement {
    sid       = "GatewayEndpointServices"
    actions   = ["ec2:CreateVpcEndpoint"]
    resources = ["${local.ec2_arn}:vpc-endpoint/*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "ec2:VpceServiceName"
      values = [
        "com.amazonaws.${var.aws_region}.s3",
        "com.amazonaws.${var.aws_region}.dynamodb",
      ]
    }
  }

  # --- Tagging. Tags now decide access, so who can set them matters. ---

  # Tag a resource while creating it.
  statement {
    sid       = "TagOnCreate"
    actions   = ["ec2:CreateTags"]
    resources = ["${local.ec2_arn}:*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEquals"
      variable = "ec2:CreateAction"
      values   = [for a in concat(local.create_in_vpc_actions, ["ec2:CreateVpc", "ec2:CreateVpcEndpoint"]) : trimprefix(a, "ec2:")]
    }
  }

  # Edit tags on its own resources, without moving them to another environment.
  statement {
    sid       = "EditOwnTags"
    actions   = ["ec2:CreateTags"]
    resources = ["${local.ec2_arn}:*"]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "StringEqualsIfExists"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }
  }

  # Remove named tags from its own resources, but never the Environment tag.
  statement {
    sid       = "RemoveOwnTags"
    actions   = ["ec2:DeleteTags"]
    resources = ["${local.ec2_arn}:*"]

    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }

    condition {
      test     = "Null"
      variable = "aws:TagKeys"
      values   = ["false"]
    }

    condition {
      test     = "ForAllValues:StringNotEquals"
      variable = "aws:TagKeys"
      values   = ["Environment"]
    }
  }

  # Exception: AWS creates each VPC's default security group without tags, and
  # Terraform has to tag it before managing it. This lets the role claim any
  # untagged security group, but no other kind of untagged resource.
  statement {
    sid       = "ClaimDefaultSecurityGroup"
    actions   = ["ec2:CreateTags"]
    resources = ["${local.ec2_arn}:security-group/*"]

    condition {
      test     = "Null"
      variable = "aws:ResourceTag/Environment"
      values   = ["true"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Environment"
      values   = [each.key]
    }
  }

  # Backstop: a deny always wins, so this still protects other environments if
  # one of the statements above is ever made too broad.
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
