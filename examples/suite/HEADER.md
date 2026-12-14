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
