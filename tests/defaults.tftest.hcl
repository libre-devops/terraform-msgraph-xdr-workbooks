# Tests with a mocked msgraph provider: no cloud, no credentials. They pin the contract: JSON files
# and HCL workbooks go through one pipeline, the key gives the id and the id gives the address, the
# body is the name and the whole document and nothing else, the delete follows the workbook, and
# the guard fails a plan that carries any problem, one run per kind of problem.

mock_provider "msgraph" {}

# What Graph would answer, for the runs that apply.
override_resource {
  target = msgraph_update_resource.this
  values = {
    id = "8cacf1c4-cb93-5e45-aa8a-6ba94a204db9"
    output = {
      created_at = "2026-12-14T09:00:00Z"
      created_by = "analyst@contoso.com"
      etag       = "W/\"0x8DE000000000001\""
      updated_at = "2026-12-14T10:00:00Z"
      updated_by = "terraform@contoso.com"
    }
  }
}

run "nothing_by_default" {
  command = plan

  assert {
    condition     = length(msgraph_update_resource.this) + length(msgraph_resource_action.delete) + length(terraform_data.id) == 0
    error_message = "With no directory and no HCL workbooks, nothing should be created."
  }

  assert {
    condition     = length(output.ids) == 0 && length(output.workbooks) == 0
    error_message = "With no workbooks, the outputs should be empty."
  }
}

run "reads_the_directory" {
  command = plan

  variables {
    workbooks_dir = "tests/fixtures/valid"
  }

  assert {
    condition     = toset(keys(msgraph_update_resource.this)) == toset(["overview", "Sign-in review"])
    error_message = "Each file should become one workbook, keyed by its file name whatever its folder."
  }

  # The ids are written out, not worked out again: changing how the module derives an id would
  # delete and recreate every deployed workbook, so this must fail if anyone does.
  assert {
    condition     = msgraph_update_resource.this["overview"].url == "security/workbooks/8cacf1c4-cb93-5e45-aa8a-6ba94a204db9" && msgraph_update_resource.this["Sign-in review"].url == "security/workbooks/edaaa61c-3704-5a17-854a-4e96fe836db6"
    error_message = "A workbook's address should be the collection and the GUID worked out from its key."
  }

  assert {
    condition     = alltrue([for k, r in msgraph_update_resource.this : r.api_version == "beta" && r.update_method == "PATCH" && r.ignore_missing_property == true])
    error_message = "Every workbook should be written with PATCH on Graph beta, with the provider's default drift rule."
  }

  assert {
    condition     = alltrue([for k, r in msgraph_update_resource.this : toset(keys(r.body)) == toset(["content", "name"])])
    error_message = "The body should be the name and the content and nothing else: the id goes in the address."
  }

  assert {
    condition     = msgraph_update_resource.this["overview"].body.name == "overview" && msgraph_update_resource.this["Sign-in review"].body.name == "Sign-in review"
    error_message = "A file's name without .json should be the workbook's display name."
  }

  assert {
    condition     = msgraph_update_resource.this["overview"].body.content.version == "Notebook/1.0" && msgraph_update_resource.this["overview"].body.content.items[0].content.json == "Start here: open incidents, then the alerts behind them." && msgraph_update_resource.this["overview"].body.content.items[1].content.gridSettings.rowLimit == 15 && msgraph_update_resource.this["overview"].body.content.items[1].content.gridSettings.filter == true && msgraph_update_resource.this["overview"].body.content.isLocked == false
    error_message = "The file's JSON should be sent as the content, with its text, numbers and booleans as written."
  }

  assert {
    condition     = msgraph_update_resource.this["overview"].body.content.items[1].content.query == "AlertInfo\n| summarize arg_max(Timestamp, Severity) by AlertId\n| summarize Alerts = count() by Severity\n| order by Alerts desc"
    error_message = "A query should be sent as written, line breaks included."
  }

  assert {
    condition     = contains(keys(msgraph_update_resource.this["overview"].body.content.items[1].content.gridSettings.formatters[0].formatOptions.thresholdsGrid[2]), "thresholdValue") && msgraph_update_resource.this["overview"].body.content.items[1].content.gridSettings.formatters[0].formatOptions.thresholdsGrid[2].thresholdValue == null
    error_message = "A null in the file should stay in the content, as a null."
  }

  assert {
    condition     = msgraph_update_resource.this["overview"].body.content["$schema"] == "https://github.com/Microsoft/Application-Insights-Workbooks/blob/master/schema/workbook.json" && length(msgraph_update_resource.this["overview"].body.content.fallbackResourceIds) == 0
    error_message = "A key that starts with a dollar sign and an empty list should both be sent."
  }

  assert {
    condition     = length(msgraph_update_resource.this["Sign-in review"].body.content.items) == 2
    error_message = "Every item of a list in the file should be sent."
  }

  assert {
    condition     = toset(keys(msgraph_resource_action.delete)) == toset(keys(msgraph_update_resource.this)) && alltrue([for k, a in msgraph_resource_action.delete : a.resource_url == msgraph_update_resource.this[k].url && a.method == "DELETE" && a.when == "destroy" && a.api_version == "beta"])
    error_message = "Each workbook should have a DELETE on its own address that runs on destroy only."
  }

  assert {
    condition     = alltrue([for k, a in msgraph_resource_action.delete : a.body == null && a.action == null])
    error_message = "The delete should carry no body and no action path."
  }

  assert {
    condition     = toset(keys(terraform_data.id)) == toset(keys(msgraph_update_resource.this)) && terraform_data.id["overview"].input == "8cacf1c4-cb93-5e45-aa8a-6ba94a204db9"
    error_message = "Each workbook's id should be kept, so a change of id replaces the workbook."
  }

  assert {
    condition     = output.ids == { "Sign-in review" = "edaaa61c-3704-5a17-854a-4e96fe836db6", overview = "8cacf1c4-cb93-5e45-aa8a-6ba94a204db9" }
    error_message = "The ids output should map each key to its GUID, known at plan time."
  }

  assert {
    condition     = output.workbooks["Sign-in review"].file == "identity/Sign-in review.json" && output.workbooks["Sign-in review"].source == "workbooks_dir" && output.workbooks["Sign-in review"].name == "Sign-in review" && output.workbooks["Sign-in review"].url == "security/workbooks/edaaa61c-3704-5a17-854a-4e96fe836db6"
    error_message = "The workbooks output should say where each workbook came from and where it lives."
  }
}

run "hcl_workbooks_join_the_directory" {
  command = plan

  variables {
    workbooks_dir = "tests/fixtures/valid"
    workbooks = {
      threat-hunting = {
        content = "{\"version\":\"Notebook/1.0\",\"items\":[]}"
      }
      adopted = {
        id      = "ba989c62-af63-b8de-286d-7474ec579357"
        name    = "Taken over from the portal"
        content = "{\"version\":\"Notebook/1.0\",\"items\":[{\"type\":1,\"content\":{\"json\":\"Now in code.\"},\"name\":\"note\"}]}"
      }
    }
  }

  assert {
    condition     = toset(keys(msgraph_update_resource.this)) == toset(["adopted", "overview", "Sign-in review", "threat-hunting"])
    error_message = "HCL workbooks should join the directory's."
  }

  assert {
    condition     = msgraph_update_resource.this["threat-hunting"].body.name == "threat-hunting" && msgraph_update_resource.this["threat-hunting"].url == "security/workbooks/3fa7b73c-c21b-5fb4-8286-22b036259499"
    error_message = "An HCL workbook's key should be its name and give its id, unless it sets them."
  }

  assert {
    condition     = msgraph_update_resource.this["adopted"].body.name == "Taken over from the portal" && msgraph_update_resource.this["adopted"].url == "security/workbooks/ba989c62-af63-b8de-286d-7474ec579357" && msgraph_resource_action.delete["adopted"].resource_url == "security/workbooks/ba989c62-af63-b8de-286d-7474ec579357"
    error_message = "A workbook that sets name and id should be written to, and deleted from, that id under that name."
  }

  assert {
    condition     = msgraph_update_resource.this["adopted"].body.content.version == "Notebook/1.0" && msgraph_update_resource.this["adopted"].body.content.items[0].type == 1 && msgraph_update_resource.this["adopted"].body.content.items[0].content.json == "Now in code."
    error_message = "content given as JSON text should be sent as the JSON it holds."
  }

  assert {
    condition     = output.workbooks["adopted"].source == "workbooks" && output.workbooks["adopted"].file == "workbooks[\"adopted\"]" && output.workbooks["adopted"].id == "ba989c62-af63-b8de-286d-7474ec579357"
    error_message = "The workbooks output should name the HCL input a workbook came from."
  }
}

run "inputs_reach_both_resources" {
  command = plan

  variables {
    workbooks_dir             = "tests/fixtures/valid"
    api_version               = "v1.0"
    ignore_missing_property   = false
    retry_error_message_regex = ["TooManyRequests"]
    timeouts = {
      create = "10m"
      delete = "7m"
      read   = "5m"
      update = "9m"
    }
  }

  assert {
    condition     = msgraph_update_resource.this["overview"].api_version == "v1.0" && msgraph_resource_action.delete["overview"].api_version == "v1.0"
    error_message = "A new workbook should be written and deleted through the version given."
  }

  assert {
    condition     = msgraph_update_resource.this["overview"].ignore_missing_property == false
    error_message = "ignore_missing_property should reach the workbook."
  }

  assert {
    condition     = msgraph_update_resource.this["overview"].retry.error_message_regex == tolist(local.retry.error_message_regex) && msgraph_resource_action.delete["overview"].retry.error_message_regex == tolist(local.retry.error_message_regex)
    error_message = "The retry expressions should reach the workbook and its delete."
  }

  assert {
    condition     = msgraph_update_resource.this["overview"].timeouts.create == "10m" && msgraph_update_resource.this["overview"].timeouts.read == "5m" && msgraph_update_resource.this["overview"].timeouts.update == "9m" && msgraph_resource_action.delete["overview"].timeouts.delete == "7m"
    error_message = "The timeouts should reach the workbook, and the delete's should reach the delete."
  }
}

run "graph_parts_are_reported_once_applied" {
  command = apply

  variables {
    workbooks_dir = "tests/fixtures/shared-names"
  }

  assert {
    condition     = output.workbooks["triage"].created_by == "analyst@contoso.com" && output.workbooks["triage"].updated_by == "terraform@contoso.com" && output.workbooks["triage"].updated_at == "2026-12-14T10:00:00Z" && output.workbooks["triage"].etag == "W/\"0x8DE000000000001\""
    error_message = "Once applied, the workbooks output should carry what Graph reports."
  }
}

# Continues from the applied run above: the provider replaces an action whose api_version changes,
# and replacing the delete would delete the workbook.
run "a_new_api_version_deletes_nothing" {
  command = plan

  variables {
    workbooks_dir = "tests/fixtures/shared-names"
    api_version   = "v1.0"
  }

  assert {
    condition     = msgraph_update_resource.this["triage"].api_version == "v1.0"
    error_message = "The workbook should move to the new version."
  }

  assert {
    condition     = msgraph_resource_action.delete["triage"].api_version == "beta"
    error_message = "The delete should keep the version it was created with, so it is not replaced."
  }
}

run "unreadable_files_fail_the_plan" {
  command = plan

  variables {
    workbooks_dir = "tests/fixtures/unreadable"
  }

  expect_failures = [terraform_data.guard]
}

run "a_list_is_not_a_workbook" {
  command = plan

  variables {
    workbooks_dir = "tests/fixtures/list"
  }

  expect_failures = [terraform_data.guard]
}

run "content_that_is_not_json_fails_the_plan" {
  command = plan

  variables {
    workbooks = {
      broken = { content = "version: 1.0" }
    }
  }

  expect_failures = [terraform_data.guard]
}

run "content_that_is_text_fails_the_plan" {
  command = plan

  variables {
    workbooks = {
      text = { content = "\"a workbook\"" }
    }
  }

  expect_failures = [terraform_data.guard]
}

run "empty_name_fails_the_plan" {
  command = plan

  variables {
    workbooks = {
      nameless = { name = "  ", content = "{}" }
    }
  }

  expect_failures = [terraform_data.guard]
}

run "long_name_fails_the_plan" {
  command = plan

  variables {
    workbooks = {
      long = { name = join("", [for i in range(257) : "a"]), content = "{}" }
    }
  }

  expect_failures = [terraform_data.guard]
}

run "the_longest_name_passes" {
  command = plan

  variables {
    workbooks = {
      long = { name = join("", [for i in range(256) : "a"]), content = "{\"version\":\"Notebook/1.0\",\"items\":[]}" }
    }
  }

  assert {
    condition     = length(msgraph_update_resource.this["long"].body.name) == 256
    error_message = "A name of 256 characters is the longest Graph takes, and should pass."
  }
}

run "id_that_is_not_a_guid_fails_the_plan" {
  command = plan

  variables {
    workbooks = {
      adopted = { id = "threat-hunting", content = "{}" }
    }
  }

  expect_failures = [terraform_data.guard]
}

run "id_in_upper_case_fails_the_plan" {
  command = plan

  variables {
    workbooks = {
      adopted = { id = "BA989C62-AF63-B8DE-286D-7474EC579357", content = "{}" }
    }
  }

  expect_failures = [terraform_data.guard]
}

run "id_with_a_trailing_line_fails_the_plan" {
  command = plan

  variables {
    workbooks = {
      adopted = { id = "ba989c62-af63-b8de-286d-7474ec579357\n", content = "{}" }
    }
  }

  expect_failures = [terraform_data.guard]
}

run "two_files_with_one_name_fail_the_plan" {
  command = plan

  variables {
    workbooks_dir = "tests/fixtures/duplicates"
  }

  expect_failures = [terraform_data.guard]
}

run "a_key_in_both_inputs_fails_the_plan" {
  command = plan

  variables {
    workbooks_dir = "tests/fixtures/valid"
    workbooks = {
      overview = { content = "{}" }
    }
  }

  expect_failures = [terraform_data.guard]
}

run "two_workbooks_with_one_id_fail_the_plan" {
  command = plan

  variables {
    workbooks = {
      first  = { id = "ba989c62-af63-b8de-286d-7474ec579357", content = "{}" }
      second = { id = "ba989c62-af63-b8de-286d-7474ec579357", content = "{}" }
    }
  }

  expect_failures = [terraform_data.guard]
}

run "an_id_taken_from_another_key_fails_the_plan" {
  command = plan

  variables {
    workbooks_dir = "tests/fixtures/valid"
    workbooks = {
      # The GUID the module works out for the overview file.
      clash = { id = "8cacf1c4-cb93-5e45-aa8a-6ba94a204db9", content = "{}" }
    }
  }

  expect_failures = [terraform_data.guard]
}

run "api_version_is_checked" {
  command = plan

  variables {
    api_version = "v2.0"
  }

  expect_failures = [var.api_version]
}

run "shared_names_warn" {
  command = plan

  variables {
    workbooks_dir = "tests/fixtures/shared-names"
    workbooks = {
      second = { name = "Triage", content = "{\"version\":\"Notebook/1.0\",\"items\":[]}" }
    }
  }

  expect_failures = [check.names_unique]
}

run "an_arm_template_warns" {
  command = plan

  variables {
    workbooks_dir = "tests/fixtures/arm"
  }

  expect_failures = [check.content_is_a_workbook]
}

# The ARM run above also proves a template is reported once: a second warning would fail it.
run "a_document_that_is_not_a_notebook_warns" {
  command = plan

  variables {
    workbooks_dir = "tests/fixtures/not-a-notebook"
  }

  expect_failures = [check.content_is_a_notebook]
}

run "an_empty_object_warns" {
  command = plan

  variables {
    workbooks = {
      empty = { content = "{}" }
    }
  }

  expect_failures = [check.content_is_a_notebook]
}

run "items_that_are_not_a_list_warn" {
  command = plan

  variables {
    workbooks = {
      keyed = { content = "{\"version\":\"Notebook/1.0\",\"items\":{\"first\":{\"type\":1}}}" }
    }
  }

  expect_failures = [check.content_is_a_notebook]
}

run "a_notebook_without_items_warns" {
  command = plan

  variables {
    workbooks = {
      bare = { content = "{\"version\":\"Notebook/1.0\"}" }
    }
  }

  expect_failures = [check.content_is_a_notebook]
}

# A warning only: the workbook is still planned, in case Graph one day takes another shape.
run "a_document_that_is_not_a_notebook_is_still_planned" {
  command = plan

  variables {
    workbooks_dir = "tests/fixtures/not-a-notebook"
  }

  assert {
    condition     = msgraph_update_resource.this["dashboard"].body.content.version == "1.0"
    error_message = "A document that draws the warning should still be sent as written."
  }

  expect_failures = [check.content_is_a_notebook]
}

run "example_workbooks_pass_the_checks" {
  command = plan

  variables {
    workbooks_dir = "examples/complete/workbooks"
  }

  assert {
    condition     = length(msgraph_update_resource.this) == 2
    error_message = "The complete example's workbooks should pass every check."
  }
}

run "minimal_example_passes_the_checks" {
  command = plan

  variables {
    workbooks_dir = "examples/minimal/workbooks"
  }

  assert {
    condition     = length(msgraph_update_resource.this) == 1
    error_message = "The minimal example's workbook should pass every check."
  }
}

run "the_suite_passes_the_checks" {
  command = plan

  variables {
    workbooks_dir = "examples/suite/workbooks"
  }

  # Written out for the same reason as the ids above: someone who applied the suite has these
  # workbooks, and renaming a file would delete one and create another.
  assert {
    condition = output.ids == {
      "Attack surface reduction" = "1919544a-e92f-5df4-a3d7-3328ab0b9093"
      "Cloud app activity"       = "a68105de-ab1b-5318-9ea4-db992ba0cb7e"
      "Device health"            = "48644b35-ea23-5de5-b40f-b0223df04418"
      "Email protection"         = "980bc2f4-b1e6-509c-bf27-8fb9d99dbc1e"
      "Identity sign-ins"        = "6e7610d4-43c7-53f9-a628-93fb7c53c739"
      "Security alerts"          = "f158fd73-af12-53da-b9cf-9cc9b5a60f8e"
      "Vulnerability management" = "acc19fe1-968b-5322-8fcd-f42683cc9a13"
    }
    error_message = "The suite should be these seven workbooks under these ids."
  }

  assert {
    condition     = alltrue([for k, r in msgraph_update_resource.this : r.body.content.version == "Notebook/1.0" && length(r.body.content.items) >= 5 && r.body.content.fallbackResourceIds == []])
    error_message = "Every workbook in the suite should be a whole Notebook/1.0 document, bound to no workspace."
  }
}
