# One SecureString parameter per secret. Terraform creates the parameter and
# its access policy; the value is set out of band (see infra/README.md) and is
# never written to state after the placeholder.
resource "aws_ssm_parameter" "secret" {
  for_each = toset(var.secret_names)

  name        = "/${var.name}/${var.environment}/${each.value}"
  description = "${each.value} for ${var.name}"
  type        = "SecureString"
  value       = "set-me"

  lifecycle {
    ignore_changes = [value]
  }
}
