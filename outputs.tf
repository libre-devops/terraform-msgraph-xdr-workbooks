output "ids" {
  description = "Map of workbook key to its id, the GUID in its Graph address."
  value       = { for k, b in local.bodies : k => local.ids[k] }
}

output "workbooks" {
  description = <<DESC
Every workbook this module manages, by key: its id, display name and Graph address, where it came
from (workbooks_dir or workbooks) and the file, and what Graph reports: who created it and who last
changed it, when, and its ETag. Graph's parts are null until the first apply.
DESC
  value = {
    for k, b in local.bodies : k => {
      created_at = try(tostring(msgraph_update_resource.this[k].output.created_at), null)
      created_by = try(tostring(msgraph_update_resource.this[k].output.created_by), null)
      etag       = try(tostring(msgraph_update_resource.this[k].output.etag), null)
      file       = local.workbooks[k].file
      id         = local.ids[k]
      name       = b.name
      source     = local.workbooks[k].source
      updated_at = try(tostring(msgraph_update_resource.this[k].output.updated_at), null)
      updated_by = try(tostring(msgraph_update_resource.this[k].output.updated_by), null)
      url        = local.urls[k]
    }
  }
}
