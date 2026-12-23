terraform {
  required_version = ">= 1.8.0"

  required_providers {
    vercel = {
      source  = "vercel/vercel"
      version = "~> 5.0, != 5.34.0"
    }
  }
}
