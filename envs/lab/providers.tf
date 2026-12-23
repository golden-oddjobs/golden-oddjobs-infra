provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "golden-oddjobs"
      Environment = "lab"
      ManagedBy   = "opentofu"
      Repository  = "github.com/golden-oddjobs/golden-oddjobs-infra"
    }
  }
}

provider "vercel" {
  team = var.vercel_team
}
