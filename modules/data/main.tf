resource "aws_dynamodb_table" "operation_log" {
  name         = "OperationLog"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "day"
  range_key    = "sk"

  attribute {
    name = "day"
    type = "S"
  }

  attribute {
    name = "sk"
    type = "S"
  }

  attribute {
    name = "actor"
    type = "S"
  }

  global_secondary_index {
    name            = "actor-index"
    projection_type = "ALL"

    key_schema {
      attribute_name = "actor"
      key_type       = "HASH"
    }

    key_schema {
      attribute_name = "sk"
      key_type       = "RANGE"
    }
  }

  server_side_encryption {
    enabled = true
  }

  tags = { Name = "OperationLog" }
}

resource "aws_dynamodb_table" "profile" {
  name         = "Perfil"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "sub"

  attribute {
    name = "sub"
    type = "S"
  }

  server_side_encryption {
    enabled = true
  }

  tags = { Name = "Perfil" }
}
