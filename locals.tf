# -------------------------------------------------------------------------------------------------
# The workbook pipeline: gather the JSON files and the HCL workbooks, check each against what Graph's
# security workbook accepts, and build the request body. Every problem in every file is collected
# into violations, which the guard in main.tf fails the plan on, so an analyst sees them all in one
# run.
# -------------------------------------------------------------------------------------------------

locals {
  collection = "security/workbooks"

  # A workbook id as Graph returns it: a GUID in lower case.
  guid_pattern = "^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$"

  # Graph's limit on a workbook's name.
  name_max_length = 256

  # What stands in for content that is not JSON, so the checks can name the file it came from.
  unreadable = "__NOT_JSON__"
}

# ---- gather -------------------------------------------------------------------------------------
locals {
  dir_files = var.workbooks_dir != null ? fileset(var.workbooks_dir, "**/*.json") : toset([])

  file_workbooks = [
    for f in local.dir_files : {
      key     = trimsuffix(basename(f), ".json")
      file    = f
      source  = "workbooks_dir"
      id      = null
      name    = trimsuffix(basename(f), ".json")
      content = try(jsondecode(file("${var.workbooks_dir}/${f}")), local.unreadable)
    }
  ]

  hcl_workbooks = [
    for k, w in var.workbooks : {
      key     = k
      file    = "workbooks[\"${k}\"]"
      source  = "workbooks"
      id      = w.id
      name    = w.name == null ? k : w.name
      content = try(jsondecode(w.content), local.unreadable)
    }
  ]

  # Grouped by key, so two workbooks claiming one key are reported and neither silently wins.
  workbooks_by_key = { for w in concat(local.file_workbooks, local.hcl_workbooks) : w.key => w... }
  workbooks        = { for k, ws in local.workbooks_by_key : k => ws[0] }

  # Graph takes the caller's GUID in the address, "for repeatable deployments": the same workbook is
  # replaced on every apply, in any tenant, with or without state. The GUID comes from the key
  # unless the workbook gives one. Never change how it is worked out: every workbook already
  # deployed would be deleted and created again under a new id.
  ids = {
    for k, w in local.workbooks : k => w.id != null ? w.id : uuidv5("url", "libre-devops/xdr-workbooks/${k}")
  }

  # Grouped by id, to report two keys that would write to one workbook, and by name, for the
  # advisory check on workbooks the portal would show alike.
  keys_by_id   = { for k, id in local.ids : id => k... }
  keys_by_name = { for k, w in local.workbooks : lower(trimspace(w.name)) => k... }
}

# ---- check ---------------------------------------------------------------------------------------
locals {
  workbook_violations = {
    for k, w in local.workbooks : k => compact([
      try(w.content == local.unreadable, false) ? "${w.file}: ${w.source == "workbooks" ? "content is" : "the file is"} not readable as JSON" : "",
      can(keys(w.content)) || try(w.content == local.unreadable, false) ? "" : "${w.file}: ${w.source == "workbooks" ? "content" : "the file"} must be a JSON object, the workbook's document: Graph takes no list, text or number",
      length(trimspace(w.name)) > 0 && length(w.name) <= local.name_max_length ? "" : "${w.file}: name must be 1 to ${local.name_max_length} characters",
      w.id == null || can(regex(local.guid_pattern, w.id)) ? "" : "${w.file}: id must be a GUID in lower case, such as ba989c62-af63-b8de-286d-7474ec579357",
    ])
  }

  violations = sort(concat(
    [
      for k, ws in local.workbooks_by_key :
      "workbook \"${k}\" is given more than once: ${join(", ", [for w in ws : w.file])}" if length(ws) > 1
    ],
    [
      for id, ks in local.keys_by_id :
      "workbook id ${id} is used by more than one workbook: ${join(", ", [for k in ks : local.workbooks[k].file])}" if length(ks) > 1
    ],
    flatten(values(local.workbook_violations)),
  ))
}

# ---- build ---------------------------------------------------------------------------------------
locals {
  # Only a workbook with no problems gets a body; the guard fails the plan for the rest. The body is
  # the whole of what Graph takes: the id goes in the address, never here.
  bodies = {
    for k, w in local.workbooks : k => {
      name    = w.name
      content = w.content
    } if length(local.workbook_violations[k]) == 0 && length(local.workbooks_by_key[k]) == 1 && length(local.keys_by_id[local.ids[k]]) == 1
  }

  urls = { for k, b in local.bodies : k => "${local.collection}/${local.ids[k]}" }
}

# ---- advise --------------------------------------------------------------------------------------
locals {
  # A document shaped like an ARM template, which is how a classic Sentinel workbook is exported.
  arm_templates = sort([
    for k, b in local.bodies : local.workbooks[k].file
    if can(regex("deploymentTemplate", tostring(b.content["$schema"])))
  ])

  # A document that is not what the portal's workbook editor reads and writes: an object whose
  # version is Notebook/1.0, with a list of items. An ARM template is reported as one, not twice.
  not_notebooks = sort([
    for k, b in local.bodies : local.workbooks[k].file
    if !contains(local.arm_templates, local.workbooks[k].file) && !(try(b.content.version, null) == "Notebook/1.0" && try(startswith(jsonencode(b.content.items), "["), false))
  ])
}

# The provider looks for these in every answer from Graph. An expression that also fits one that worked
# would send the call again, so each has to come after a status of 400 or more. One that names the
# RESPONSE itself is used as it is.
locals {
  retry_expressions = [
    for expression in coalesce(var.retry_error_message_regex, []) :
    strcontains(expression, "RESPONSE") ? expression : "(?s)RESPONSE [45][0-9]{2}: .*(?:${expression})"
  ]
  retry = length(local.retry_expressions) == 0 ? null : { error_message_regex = local.retry_expressions }
}
