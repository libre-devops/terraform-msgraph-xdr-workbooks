locals {
  # A workbook built in HCL, for content a stack works out: here, a line for each team.
  teams = ["Identity", "Endpoint", "Cloud"]

  rota = {
    version = "1.0"
    title   = "Security operations rota"
    items = [
      for team in local.teams : {
        type = "text"
        text = "${team}: today's analyst is in the on-call channel."
      }
    ]
    settings = {
      showTitle = true
    }
  }

  # A workbook that already exists is taken over by giving its GUID: the first apply replaces its
  # name and content with these, and the workbook keeps its id. Workbooks belong to each tenant, so
  # the GUID comes in as a variable, and with none given nothing is taken over.
  taken_over = var.existing_workbook_id == null ? {} : {
    incident-review = {
      id   = var.existing_workbook_id
      name = "Incident review"
      content = jsonencode({
        version = "1.0"
        title   = "Incident review"
        items = [
          {
            type = "text"
            text = "Last week's incidents, by how long each took to close."
          }
        ]
      })
    }
  }
}

module "xdr_workbooks" {
  source = "../.."

  # One *.json file per workbook, in any folders. The file name is the key and the display name.
  workbooks_dir = "${path.module}/workbooks"

  # Workbooks in HCL join the directory's. The key is the display name unless name is set.
  workbooks = merge(
    {
      rota = {
        name    = "Security operations rota"
        content = jsonencode(local.rota)
      }
    },
    local.taken_over,
  )

  api_version = "beta"

  # False would also report a property removed from a workbook in the portal.
  ignore_missing_property = true

  retry_error_message_regex = ["TooManyRequests"]

  timeouts = {
    create = "10m"
    delete = "10m"
    read   = "5m"
    update = "10m"
  }
}
