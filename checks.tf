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
    condition     = length(local.arm_templates) == 0
    error_message = "These look like ARM templates, the export of a classic Sentinel workbook, and not a workbook's own JSON document (advisory): ${join(", ", local.arm_templates)}"
  }
}

# Advisory only: a Defender workbook's document is the one the portal's workbook editor shows under
# Advanced Editor, an object whose version is Notebook/1.0 with a list of items. Microsoft's own
# packaging tool refuses anything else, but Graph types content as an open object, so another shape
# may be stored and then draw nothing. A warning and not an error, in case Graph takes more one day.
check "content_is_a_notebook" {
  assert {
    condition     = length(local.not_notebooks) == 0
    error_message = "These are not Notebook/1.0 documents with a list of items, which is what the Defender portal's workbook editor reads and writes (advisory): ${join(", ", local.not_notebooks)}"
  }
}
