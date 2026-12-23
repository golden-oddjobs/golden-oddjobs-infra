data "vercel_project" "this" {
  name = var.project_name
}

resource "vercel_project_environment_variable" "this" {
  for_each = var.environment

  project_id = data.vercel_project.this.id
  key        = each.key
  value      = each.value
  target     = ["production", "preview"]
  sensitive  = false
  comment    = "Managed by golden-oddjobs-infra"
}

# Vite inlines environment variables at build time.
resource "vercel_deployment" "production" {
  project_id = data.vercel_project.this.id
  ref        = var.git_ref
  production = true

  lifecycle {
    replace_triggered_by = [vercel_project_environment_variable.this]
  }
}
