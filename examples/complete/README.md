<!--
  Header for the complete example README. Edit this file, then run `just docs`
  (or ./Sort-LdoTerraform.ps1 -IncludeExamples) to regenerate the section between the markers.
  The example's main.tf is embedded into the README automatically (see .terraform-docs.yml).
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="200">
    </picture>
  </a>
</div>

# Complete example

Every input: two small workbooks from files in folders (a risky sign-in review and a device
triage page, both over advanced hunting), one built in HCL with a name that differs from its key, and an existing workbook taken over when its GUID is given (with the variable left empty,
nothing is taken over). It also sets the API version, the drift rule, a retry expression and the
timeouts. Destroying it deletes the workbooks it manages, the one taken over included. Needs
Microsoft Graph's `Workbooks.ReadWrite.All` and a tenant onboarded to the Workbooks APIs.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

<!-- BEGIN_TF_DOCS -->
## Example configuration

```hcl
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
```

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9.0, < 2.0.0 |
| <a name="requirement_msgraph"></a> [msgraph](#requirement\_msgraph) | >= 0.6.0, < 1.0.0 |

## Providers

No providers.

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_xdr_workbooks"></a> [xdr\_workbooks](#module\_xdr\_workbooks) | ../.. | n/a |

## Resources

No resources.

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_existing_workbook_id"></a> [existing\_workbook\_id](#input\_existing\_workbook\_id) | The GUID of a workbook already in the tenant, to take over: the first apply replaces its name and content. Null takes over nothing, so the example applies anywhere. | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_ids"></a> [ids](#output\_ids) | Map of workbook key to its id. |
| <a name="output_workbooks"></a> [workbooks](#output\_workbooks) | Each workbook, with what Graph reports about it. |
<!-- END_TF_DOCS -->
