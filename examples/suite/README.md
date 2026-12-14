<!--
  Header for the suite example README. Edit this file, then run `just docs`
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

# Suite example

Seven ready-made workbooks for a security operations team, each a JSON file in
[`workbooks`](./workbooks): email protection, security alerts, identity sign-ins, device health,
attack surface reduction, vulnerability management and cloud app activity. They query Microsoft
Defender XDR advanced hunting and nothing else, so they need no Log Analytics workspace. The
[module README](../../README.md#the-workbook-suite) says what each one answers, how they are built
and what was checked.

Applying this creates seven workbooks in the tenant and costs nothing; a workbook runs queries only
while someone has it open. Destroying it deletes them. Needs Microsoft Graph's
`Workbooks.ReadWrite.All` and a tenant onboarded to the Workbooks APIs.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

<!-- BEGIN_TF_DOCS -->
## Example configuration

```hcl
module "xdr_workbooks" {
  source = "../.."

  # The suite: seven workbooks over Microsoft Defender XDR advanced hunting, one file each. Copy the
  # workbooks folder into a stack of your own, delete the files you do not want, and edit the rest.
  # A file's name is its workbook's key, its display name and the source of its id, so renaming a
  # file deletes that workbook and creates another.
  workbooks_dir = "${path.module}/workbooks"

  # Seven documents go to Graph one after another: wait and try again if it asks for a pause.
  retry_error_message_regex = ["TooManyRequests"]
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
