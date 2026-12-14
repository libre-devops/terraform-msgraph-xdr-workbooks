# The guard: one place where every problem found in locals.tf fails the plan together, so an analyst
# sees every problem across every file in a single run instead of one apply at a time.
resource "terraform_data" "guard" {
  lifecycle {
    precondition {
      condition     = length(local.violations) == 0
      error_message = "${length(local.violations)} workbook problem(s):\n  - ${join("\n  - ", local.violations)}"
    }
  }
}

# A workbook's id, kept so that a change of id replaces the workbook below. The provider would
# otherwise update it in place: write the new address and forget the old one.
resource "terraform_data" "id" {
  for_each = local.urls

  input = local.ids[each.key]

  depends_on = [terraform_data.guard]
}

# One workbook per checked workbook, from the JSON directory and the HCL input alike. Graph's PATCH
# on a workbook's own address creates the workbook when the id is new and replaces its name and
# content when it is not, and it must carry both every time. msgraph_update_resource sends exactly
# that, the whole body on create and on every change, where msgraph_resource would send only the
# keys that changed. It reads the workbook back on every plan, so a change made in the portal shows
# as a change to put back, and a workbook deleted there is created again.
resource "msgraph_update_resource" "this" {
  for_each = local.bodies

  url                     = local.urls[each.key]
  api_version             = var.api_version
  body                    = each.value
  update_method           = "PATCH"
  ignore_missing_property = var.ignore_missing_property

  response_export_values = {
    created_at = "createdAtDateTime"
    created_by = "createdByUpn"
    etag       = "etag"
    updated_at = "updatedAtDateTime"
    updated_by = "lastUpdatedByUpn"
  }

  retry = var.retry_error_message_regex == null ? null : { error_message_regex = var.retry_error_message_regex }

  timeouts {
    create = var.timeouts.create
    delete = var.timeouts.delete
    read   = var.timeouts.read
    update = var.timeouts.update
  }

  lifecycle {
    replace_triggered_by = [terraform_data.id[each.key]]
  }

  depends_on = [terraform_data.guard]
}

# The delete. msgraph_update_resource leaves what it wrote in place when it is destroyed, so this
# sends Graph's DELETE when a workbook leaves the configuration, the stack is destroyed, or the id
# changes, and does nothing at any other time. It depends on the workbook so that it exists only
# once the workbook does, and goes first on the way out.
resource "msgraph_resource_action" "delete" {
  for_each = local.bodies

  resource_url = local.urls[each.key]
  method       = "DELETE"
  when         = "destroy"
  api_version  = var.api_version

  retry = var.retry_error_message_regex == null ? null : { error_message_regex = var.retry_error_message_regex }

  timeouts {
    create = var.timeouts.create
    delete = var.timeouts.delete
  }

  lifecycle {
    # The provider replaces this resource when api_version changes, and replacing it is a delete.
    # Moving to v1.0 must not delete every workbook, so the delete keeps the version it began with.
    ignore_changes = [api_version]
  }

  depends_on = [msgraph_update_resource.this]
}
