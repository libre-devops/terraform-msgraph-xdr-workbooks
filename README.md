<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform MSGraph XDR Workbooks

Microsoft Defender **workbooks as code**: the tenant-scoped security workbooks of the Defender
portal, created, replaced and deleted through the Microsoft Graph beta
[`security/workbooks`](https://learn.microsoft.com/en-us/graph/api/resources/security-workbook?view=graph-rest-beta)
API with the [Microsoft/msgraph](https://registry.terraform.io/providers/Microsoft/msgraph/latest)
provider.

[![CI](https://github.com/libre-devops/terraform-msgraph-xdr-workbooks/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-msgraph-xdr-workbooks/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-msgraph-xdr-workbooks?sort=semver&label=release)](https://github.com/libre-devops/terraform-msgraph-xdr-workbooks/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-msgraph-xdr-workbooks)](./LICENSE)

---

Graph calls these Microsoft Security workbooks: each belongs to the tenant and is a display name
and a JSON document. They are not the classic Microsoft Sentinel workbooks, which are Azure
resources beside a Log Analytics workspace: for those, use
[terraform-azurerm-sentinel-workbook](https://github.com/libre-devops/terraform-azurerm-sentinel-workbook).

An analyst keeps one `*.json` file per workbook in a folder, and the module does the rest: the file
name is the workbook's name, a change to the file replaces the workbook, and removing the file
deletes it.

It comes with [a suite of seven workbooks](#the-workbook-suite) to start from: email protection,
security alerts, identity sign-ins, device health, attack surface reduction, vulnerability
management and cloud app activity.

## What the beta API does

Tried on 22 December 2026, on a tenant given Microsoft 365 E5 that day, with
`Workbooks.ReadWrite.All`:

| Request | An application | A signed-in Global Administrator |
| ------- | -------------- | -------------------------------- |
| List workbooks | Works | Works |
| `POST`, with Microsoft's own [example](https://learn.microsoft.com/en-us/graph/api/security-post-workbooks?view=graph-rest-beta) | `403` | `403` |
| `POST`, with a notebook document | `403` | `403` |
| `PATCH` on a new GUID, which this module sends | `403` | `403` |

Each `403` reads `Access to the requested workbook operation was denied`. About 40 more forms of
write were tried as the application: other bodies down to an empty `content`, other headers, a
batch, and other ways of writing the address. Every sound one got the same `403`.

Graph does answer the rest: `400` with a reason for a body without a name or content, `404` for an
id that does not exist, `412` for an `If-Match` on one. It refuses only the save itself. So the
likeliest cause is the tenant, which Microsoft requires to be "onboarded to use the Workbooks APIs"
without saying how. If you see the same `403`, a change to the workbook or the permission will not
fix it.

## Usage

```hcl
module "xdr_workbooks" {
  source  = "libre-devops/xdr-workbooks/msgraph"
  version = "~> 1.0"

  # One *.json file per workbook, in any folders. The file name is the key and the display name.
  workbooks_dir = "${path.module}/workbooks"

  # Workbooks a stack builds, or takes over, join the directory's.
  workbooks = {
    rota = {
      name = "Security operations rota"
      content = jsonencode({
        version = "Notebook/1.0"
        items = [{
          type    = 1
          content = { json = "Today's analyst is in the on-call channel." }
          name    = "rota"
        }]
      })
    }
  }
}
```

| Change | Graph |
| ------ | ----- |
| a workbook added | `PATCH security/workbooks/{id}` with the name and the document, which creates it |
| a file's JSON, `content` or `name` changed | the same `PATCH`, which replaces the name and the whole document |
| a workbook changed or deleted in the portal | the same `PATCH` at the next apply, which puts it back |
| a file renamed, or a key changed | `DELETE` of the old workbook and `PATCH` of a new one |
| `id` changed | `DELETE security/workbooks/{old id}`, then `PATCH security/workbooks/{new id}` |
| a workbook removed, or the stack destroyed | `DELETE security/workbooks/{id}` |
| every plan | `GET security/workbooks/{id}` |

## How it maps onto Graph

Graph lets the caller choose a workbook's id: a `PATCH` to `security/workbooks/{id}` creates the
workbook when the id is new and replaces it when it is not, "for repeatable deployments" in
Microsoft's words. The module is built on that one call.

- **The id comes from the key.** Each workbook's id is a GUID worked out from its key (the file
  name, or the key in `workbooks`), so it is known at plan time and never changes while the key
  stays. The same files give the same ids in a test tenant and a production one, and applying
  again after losing the state replaces the same workbooks and adds no copies.
- **Every write is the whole workbook.** Graph wants the name and the document on every `PATCH`
  and replaces the document whole: it merges nothing. The module sends both every time.
- **The workbook is read back on every plan.** A name or a value changed in the portal shows in the
  plan and is put back by the apply, and a workbook deleted in the portal is created again under
  the same id. A property someone adds to the document in the portal is not seen until the next
  change here replaces the document; set `ignore_missing_property = false` to also see one removed.
- **Delete is a step of its own.** A workbook has a second resource beside it that does nothing
  until it is destroyed, when it sends the `DELETE`. If the workbook is already gone by then, Graph
  answers 404 and the destroy fails: apply first, which creates the workbook again, or take that
  workbook's `msgraph_resource_action.delete` out of the state with `terraform state rm`.
- **The document is sent as data, not as text.** Terraform reads the JSON and the provider writes
  it again, so what reaches Graph has the same values with the keys in alphabetical order, and a
  number written `1.0` is sent as `1`. Lists keep their order and a `null` stays a `null`. The
  provider sends every number as a 64-bit float, so a whole number above 9,007,199,254,740,992
  would lose digits: write a value that long as text.

To take over a workbook that already exists, give its GUID as `id` in `workbooks`. The plan shows a
workbook to add, and the apply replaces that workbook's name and document and keeps its id.

## The workbook document

A workbook's `content` is the JSON the portal's workbook editor shows under **Advanced Editor**: an
Azure Workbooks document whose `version` is `Notebook/1.0`, with a list of `items` (text,
parameters, queries, links and groups). What makes it a Defender workbook is where its queries
run. Each query step has `"queryType": "advancedHunting"` and names no workspace, so it reads the
Microsoft Defender XDR advanced hunting tables with the rights of the person looking:

```json
{
  "version": "Notebook/1.0",
  "items": [
    {
      "type": 3,
      "content": {
        "version": "KqlItem/1.0",
        "query": "AlertInfo\n| summarize Alerts = dcount(AlertId) by Severity",
        "size": 0,
        "timeContext": { "durationMs": 86400000 },
        "queryType": "advancedHunting",
        "visualization": "table"
      },
      "name": "alerts-by-severity"
    }
  ],
  "isLocked": false,
  "fallbackResourceIds": []
}
```

Graph's own page types `content` as an open JSON object and says no more. The shape comes from
Microsoft's tooling in [Azure/Azure-Sentinel](https://github.com/Azure/Azure-Sentinel): the script
that packages Defender workbooks
([`defenderWorkbooks.ps1`](https://github.com/Azure/Azure-Sentinel/blob/master/Tools/Create-Azure-Sentinel-Solution/common/defenderWorkbooks.ps1))
refuses one that is not "a complete Notebook/1.0 object with an items array", and the workbook
Microsoft published with it is such a document throughout. The items and their settings are those
of the [workbook schema](https://github.com/microsoft/Application-Insights-Workbooks/blob/master/schema/workbook.json),
which describes `queryType` as a number and so does not yet cover advanced hunting.

Three ways to get a document:

- **Start from the suite.** Copy a file from [`examples/suite/workbooks`](./examples/suite/workbooks)
  and change it.
- **Build it in the portal.** Make the workbook in the Defender portal, open Advanced Editor and
  save the JSON as `workbooks/Your workbook name.json`. This is also the way to change a workbook
  the module manages: edit it in the portal, then copy the JSON back to its file, or the next
  apply puts the old one back.
- **Read it from Graph.** Save the `content` of the second answer:

  ```http
  GET https://graph.microsoft.com/beta/security/workbooks?$select=id,name
  GET https://graph.microsoft.com/beta/security/workbooks/{id}
  ```

To keep managing a workbook that already exists, and not a copy of it, give its JSON through
`workbooks` with its `id`.

A classic Sentinel workbook does not move across by copying: its queries name a workspace and its
Log Analytics tables. Microsoft's page on
[moving workbooks to advanced hunting data](https://learn.microsoft.com/en-us/defender-xdr/siem-defender-workbooks)
covers what changes.

## The workbook suite

[`examples/suite`](./examples/suite) holds seven workbooks for a security operations team. Each is
one JSON file, reads advanced hunting only, and carries nothing from any tenant: no workspace, no
ids, no names.

| Workbook | What it answers | Tabs | Needs |
| -------- | --------------- | ---- | ----- |
| Email protection | What mail arrives, what is caught and how, what people click, and what is removed after delivery | Overview, Safe Links, Safe Attachments, After delivery, People and senders | Defender for Office 365 |
| Security alerts | How many alerts, how severe, raised by which product and technique, about which devices, people and files | Overview, Detection sources, Techniques, Devices, people and files, Latest alerts | Any Defender XDR product |
| Identity sign-ins | Who signs in and how: failures and why, risk, multifactor and Conditional Access coverage, locations, service principals, on-premises logons | Sign-ins, Risk, Access controls, Devices and locations, Service principals, On-premises | Microsoft Entra ID P2, and Defender for Identity for the last tab |
| Device health | What is onboarded and what is not, sensor and antivirus health, and the most exposed devices | Estate, Sensor health, Antivirus, Exposure | Defender for Endpoint, and Defender Vulnerability Management for the antivirus tab |
| Attack surface reduction | Which rules fire, on which devices and programs, and whether a rule in audit is ready to block | Overview, Ready to block, Blocks, Devices | Defender for Endpoint with the rules in audit, warn or block |
| Vulnerability management | The vulnerabilities on the most devices, the exploitable ones, the updates that fix the most, software past end of support, and settings that are not as recommended | Overview, Vulnerabilities, Software and updates, End of support, Secure configuration | Defender Vulnerability Management |
| Cloud app activity | What people and admins do in cloud apps, from where, and which applications were given consent or credentials | Overview, Admin activity, Unusual access, Applications and consent | Defender for Cloud Apps |

They share one design, so a person who has read one can read them all:

- **A banner and a purpose.** Each opens with its name, what it is for, the tables it reads and
  the product that fills them, and a line for a version, an owner and a review date. That line is
  a placeholder: put your team's details in it.
- **Filters, links, tabs.** A time range (seven days to start with; two for email and one for
  cloud apps, whose tables are large), one filter that fits the subject, links to the matching
  pages of the portal, and a tab for each question.
- **Numbers, then trends, then tables.** Each tab leads with a row of headline numbers, then
  charts, then tables. A chart draws a quiet hour as zero and not as a gap. A table carries bars
  and a trend in the cell where they help, and says in words what it means when it is empty.
  Every tab starts with a sentence on how to read it.
- **Sparing with queries.** Advanced hunting has a quota the whole tenant shares. Only the open
  tab runs its queries, each row of headline numbers is one query, and a query over a table that
  keeps a history filters on time before anything else.
- **Stable.** Every item has a fixed name and id, so a change to a workbook shows as a small diff.

### What was checked, and what was not

- Every query was parsed and analysed with Microsoft's Kusto.Language library against the table
  reference pages of the advanced hunting schema, as they stood on 14 December 2026: each table
  and column exists and each operator fits its column's type. Where those pages and a second
  schema source disagree on a type, the query is written to work with either.
- Every document validates against Microsoft's workbook schema, `queryType` aside, and uses only
  keys and values that also appear in workbooks Microsoft publishes.
- **None of them has been opened in a tenant by this project.** A query that analyses cleanly can
  still time out on a large tenant, or return nothing because a value is spelt differently in
  real data. The attack surface reduction rule names and event names are from Microsoft's rule
  reference. The antivirus mode names in Device health follow Microsoft's published hunting
  queries and not the table reference, which does not list them; that tab says so.
- The suite uses ordinary workbook features that Microsoft's one published Defender workbook
  happens not to: the coloured banner, bar charts, column labels, messages for an empty table,
  links, dates, trends and coloured values in table cells, and selecting a row to list its detail
  (in Attack surface reduction and Vulnerability management). Each is in the workbooks Microsoft
  publishes for Sentinel; none is proven in a tenant-scoped workbook until someone opens one.

Open each tab once after the first apply, and open an issue with anything that does not draw.

## What the plan refuses

Every problem in every file is reported in one run, each with the file it is in:

- a file or `content` that is not JSON, or is JSON but not an object (Graph takes no list or text)
- a name that is empty or longer than 256 characters
- an `id` that is not a GUID in lower case
- two files with the same name in different folders, or a key in `workbooks` that a file also has
- two workbooks with the same id

It warns, without failing, when:

- two workbooks share a display name, which Graph allows and the portal then lists alike
- a document looks like an ARM template, which is how a classic Sentinel workbook is exported and
  is not a workbook's own JSON
- a document is not a `Notebook/1.0` object with a list of items, which is what the portal's
  workbook editor reads and writes

## Before you use it

- **Beta, and no workbook created on a real tenant yet.** The API is in Graph beta and may change.
  See [what the beta API does](#what-the-beta-api-does), and apply the minimal example to a test
  tenant first: its one tile shows a number when the workbook has reached advanced hunting.
- **A workbook shows what its reader may see.** Microsoft says workbook permissions "don't grant
  access to the underlying data": a person without rights to a table sees its tiles empty.
- **The tenant must be onboarded.** Microsoft says "the tenant must be active and onboarded to use
  the Workbooks APIs" and gives no step for it. The API is listed for the global cloud only, not
  for the US Government or China clouds.
- **Permissions:** Microsoft Graph's `Workbooks.ReadWrite.All` (delegated or application), with
  admin consent. A signed-in user also needs Microsoft Defender XDR Unified RBAC rights, which
  Microsoft's page does not name. Personal Microsoft accounts are not supported.
- **A key is tenant-wide.** Two stacks that use the same key manage the same workbook, and each
  apply overwrites the other's. Use different keys, or give each workbook an `id` of its own.
- **One owner for each workbook.** Defender can also deploy workbooks from a connected repository
  ([terraform-msgraph-xdr-content-repositories](https://github.com/libre-devops/terraform-msgraph-xdr-content-repositories)).
  Manage a workbook one way or the other, or each will overwrite the other.
- **State holds the documents.** A workbook's JSON is kept in Terraform state, as is who created
  and last changed it. Keep nothing secret in a workbook.

## Examples

- [`examples/minimal`](./examples/minimal) - one workbook from a file.
- [`examples/complete`](./examples/complete) - every input: files in folders, a workbook built in
  HCL, and an existing workbook taken over when its GUID is given.
- [`examples/suite`](./examples/suite) - [the seven workbooks](#the-workbook-suite) above.

All three apply to any onboarded tenant and cost nothing to run, and destroying them deletes the
workbooks they made.

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**, because the recipes
wrap the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers)
PowerShell module (the same engine the `libre-devops/terraform-azure` action runs in CI). Install
just with `brew install just`, or `uv tool add rust-just` then `uv run just <recipe>`.

Run `just` to list recipes: `just update-ldo-pwsh` (install or force-update LibreDevOpsHelpers from
PSGallery), `just validate`, `just scan` (Trivy only), `just pwsh-analyze` (PSScriptAnalyzer only),
`just schema-coverage` (every provider argument and block exposed; needs uv), `just plan`,
`just apply`, `just destroy`, `just e2e`, `just test`, and `just docs`. Releasing is also `just`:
`just increment-release [patch|minor|major]` bumps, tags, and publishes a GitHub release, and the
Terraform Registry picks up the tag.

## Security scan exceptions

This module is scanned with [Trivy](https://github.com/aquasecurity/trivy); HIGH and CRITICAL
findings fail the build. Any waiver is a deliberate, reviewed decision, never a way to quiet a
finding that should be fixed. Waivers live in [`.trivyignore.yaml`](./.trivyignore.yaml) (the
machine-applied source of truth, passed to Trivy with `--ignorefile`) and are mirrored in the table
below so the reason is auditable.

| Trivy ID | Resource | Finding | Justification |
|----------|----------|---------|---------------|
| _None_   |          |         |               |

To add an exception: add an entry to `.trivyignore.yaml` (`id`, optional `paths` to scope it, and a
`statement` recording why), then add a matching row here. Both the file and this table are reviewed
in the pull request.

## Reference

The Requirements, Providers, Inputs, Outputs, and Resources below are generated by `terraform-docs`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9.0, < 2.0.0 |
| <a name="requirement_msgraph"></a> [msgraph](#requirement\_msgraph) | >= 0.6.0, < 1.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_msgraph"></a> [msgraph](#provider\_msgraph) | >= 0.6.0, < 1.0.0 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [msgraph_resource_action.delete](https://registry.terraform.io/providers/Microsoft/msgraph/latest/docs/resources/resource_action) | resource |
| [msgraph_update_resource.this](https://registry.terraform.io/providers/Microsoft/msgraph/latest/docs/resources/update_resource) | resource |
| [terraform_data.guard](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [terraform_data.id](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_api_version"></a> [api\_version](#input\_api\_version) | Microsoft Graph API version for every call. Security workbooks are beta only, so the default is<br/>beta; move to v1.0 when Microsoft promotes the API. A workbook's delete keeps the version the<br/>workbook was created with, so changing this deletes nothing. | `string` | `"beta"` | no |
| <a name="input_ignore_missing_property"></a> [ignore\_missing\_property](#input\_ignore\_missing\_property) | Whether a property this module sends, and Graph leaves out of what it returns, counts as unchanged.<br/>True, the provider's default, is the safe choice while the API is in beta. False also reports a<br/>property someone removed from a workbook in the portal, and shows a change on every plan if Graph<br/>drops something it was sent. | `bool` | `true` | no |
| <a name="input_retry_error_message_regex"></a> [retry\_error\_message\_regex](#input\_retry\_error\_message\_regex) | Regular expressions matched against Graph error messages to retry on, beyond the transient errors<br/>(408, 429 and 5xx) the provider always retries. Null retries only those. | `list(string)` | `null` | no |
| <a name="input_timeouts"></a> [timeouts](#input\_timeouts) | Timeouts for each workbook's create, read, update and delete, as Go durations such as 5m. Unset keys use the provider's defaults. | <pre>object({<br/>    create = optional(string)<br/>    delete = optional(string)<br/>    read   = optional(string)<br/>    update = optional(string)<br/>  })</pre> | `{}` | no |
| <a name="input_workbooks"></a> [workbooks](#input\_workbooks) | Workbooks written in HCL, keyed by a label that is also the display name unless name is set.<br/>content is the workbook's JSON document as text, from file() or jsonencode(): a JSON object, which<br/>Graph stores whole. The key gives the workbook its id, a GUID worked out from the key, so one key<br/>is one workbook in every tenant, and still the same workbook after a lost state. Set id to the GUID<br/>of a workbook that already exists to take it over, which replaces its name and content.<br/><br/>The directory is the analyst's path; this input is for workbooks a calling stack builds, for a name<br/>that differs from the key, and for taking over a workbook. Checked by the same rules as the files. | <pre>map(object({<br/>    content = string<br/>    id      = optional(string)<br/>    name    = optional(string)<br/>  }))</pre> | `{}` | no |
| <a name="input_workbooks_dir"></a> [workbooks\_dir](#input\_workbooks\_dir) | Directory of workbooks, one *.json file per workbook, in any folders. A file holds the workbook's<br/>JSON document and nothing else. The file name without .json is the workbook's key and its display<br/>name, and the folders only keep the files tidy: moving a file changes nothing, and renaming one<br/>deletes its workbook and creates another. Every file is checked at plan time, and the plan names<br/>each file that fails. Null reads no directory. | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_ids"></a> [ids](#output\_ids) | Map of workbook key to its id, the GUID in its Graph address. |
| <a name="output_workbooks"></a> [workbooks](#output\_workbooks) | Every workbook this module manages, by key: its id, display name and Graph address, where it came<br/>from (workbooks\_dir or workbooks) and the file, and what Graph reports: who created it and who last<br/>changed it, when, and its ETag. Graph's parts are null until the first apply. |
<!-- END_TF_DOCS -->
