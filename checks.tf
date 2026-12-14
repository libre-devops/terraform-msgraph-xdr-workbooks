# check blocks run after every plan and apply and warn, without blocking, when a workbook needs
# someone's attention. The hard rules are in locals.tf and fail the plan through the guard.

# Advisory only: Graph does not ask for a name to be unique, but two workbooks with one name cannot
# be told apart in the portal's list.
check "names_unique" {
  assert {
    # Muted while violations exist: the guard already fails that plan with the real errors.
    condition = length(local.violations) > 0 || alltrue([
      for name, ks in local.keys_by_name : length(ks) == 1
    ])
    error_message = "These workbooks share a display name, so the portal lists them alike (advisory): ${join("; ", [for name, ks in local.keys_by_name : join(", ", sort([for k in ks : local.workbooks[k].file])) if length(ks) > 1])}"
  }
}

# Advisory only: a classic Sentinel workbook is exported as an ARM template, which holds a workbook
# but is not one. Graph stores any JSON object, so it would accept the template and show nothing.
check "content_is_a_workbook" {
  assert {
    condition = alltrue([
      for k, b in local.bodies : !can(regex("deploymentTemplate", tostring(b.content["$schema"])))
    ])
    error_message = "These look like ARM templates, the export of a classic Sentinel workbook, and not a workbook's own JSON document (advisory): ${join(", ", sort([for k, b in local.bodies : local.workbooks[k].file if can(regex("deploymentTemplate", tostring(b.content["$schema"])))]))}"
  }
}
