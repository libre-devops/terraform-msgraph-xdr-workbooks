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
