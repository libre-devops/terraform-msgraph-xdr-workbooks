<!--
  Header for the minimal example README. Edit this file, then run `just docs`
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

# Minimal example

The smallest valid call: one workbook, read from the `workbooks` folder. The file name is the
workbook's key and its display name, and its id is worked out from that name, so applying this in
two tenants gives the same id in both. The workbook is a line of text and one tile that counts the
last day's alerts: a number there means the workbook reached advanced hunting. Destroying it
deletes the workbook. Needs Microsoft Graph's `Workbooks.ReadWrite.All` and a tenant onboarded to
the Workbooks APIs.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

<!-- BEGIN_TF_DOCS -->
## Example configuration

```hcl
module "xdr_workbooks" {
  source = "../.."

  # The smallest valid call: one workbook, picked up from the workbooks directory. Its file name is
  # its key and its display name, and its id is worked out from that name.
  workbooks_dir = "${path.module}/workbooks"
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

No inputs.

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_ids"></a> [ids](#output\_ids) | Map of workbook key to its id. |
| <a name="output_workbooks"></a> [workbooks](#output\_workbooks) | Each workbook, with what Graph reports about it. |
<!-- END_TF_DOCS -->
