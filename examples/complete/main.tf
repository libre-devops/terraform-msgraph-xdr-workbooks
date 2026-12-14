locals {
  # A workbook built in HCL, for content a stack works out: here, a line for each team. The document
  # is the same Notebook/1.0 JSON the portal's workbook editor shows, written as HCL: each item has
  # a type (1 is text), its content and a name.
  teams = ["Identity", "Endpoint", "Cloud"]

  rota = {
    version = "Notebook/1.0"
    items = [
      for team in local.teams : {
        type    = 1
        content = { json = "**${team}:** today's analyst is in the on-call channel." }
        name    = "rota-${lower(team)}"
      }
    ]
    isLocked            = false
    fallbackResourceIds = []
  }

  # A workbook that already exists is taken over by giving its GUID: the first apply replaces its
  # name and content with these, and the workbook keeps its id. Workbooks belong to each tenant, so
  # the GUID comes in as a variable, and with none given nothing is taken over.
  taken_over = var.existing_workbook_id == null ? {} : {
    incident-review = {
      id   = var.existing_workbook_id
      name = "Incident review"
      content = jsonencode({
        version = "Notebook/1.0"
        items = [
          {
            type    = 1
            content = { json = "Last week's incidents, by how long each took to close." }
            name    = "introduction"
          }
        ]
        isLocked            = false
        fallbackResourceIds = []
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
