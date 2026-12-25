variable "api_version" {
  description = <<DESC
Microsoft Graph API version for every call. Security workbooks are beta only, so the default is
beta; move to v1.0 when Microsoft promotes the API. A workbook's delete keeps the version the
workbook was created with, so changing this deletes nothing.
DESC
  type        = string
  default     = "beta"

  validation {
    condition     = contains(["beta", "v1.0"], var.api_version)
    error_message = "api_version must be beta or v1.0."
  }
}

variable "ignore_missing_property" {
  description = <<DESC
Whether a property this module sends, and Graph leaves out of what it returns, counts as unchanged.
True, the provider's default, is the safe choice while the API is in beta. False also reports a
property someone removed from a workbook in the portal, and shows a change on every plan if Graph
drops something it was sent.
DESC
  type        = bool
  default     = true
  nullable    = false
}

variable "retry_error_message_regex" {
  description = <<DESC
Regular expressions for errors from Graph to retry on, beyond the ones the provider always retries
(408, 429 and 5xx). Null or an empty list retries only those. Each is looked for in the status, the
error code and the message of an answer that failed, such as "does not exist". One that fits a 404
makes a refresh of something deleted outside Terraform wait until the read timeout.
DESC
  type        = list(string)
  default     = null
}

variable "timeouts" {
  description = "Timeouts for each workbook's create, read, update and delete, as Go durations such as 5m. Unset keys use the provider's defaults."
  type = object({
    create = optional(string)
    delete = optional(string)
    read   = optional(string)
    update = optional(string)
  })
  default  = {}
  nullable = false
}

variable "workbooks" {
  description = <<DESC
Workbooks written in HCL, keyed by a label that is also the display name unless name is set.
content is the workbook's JSON document as text, from file() or jsonencode(): a JSON object, which
Graph stores whole. The key gives the workbook its id, a GUID worked out from the key, so one key
is one workbook in every tenant, and still the same workbook after a lost state. Set id to the GUID
of a workbook that already exists to take it over, which replaces its name and content.

The directory is the analyst's path; this input is for workbooks a calling stack builds, for a name
that differs from the key, and for taking over a workbook. Checked by the same rules as the files.
DESC
  type = map(object({
    content = string
    id      = optional(string)
    name    = optional(string)
  }))
  default  = {}
  nullable = false
}

variable "workbooks_dir" {
  description = <<DESC
Directory of workbooks, one *.json file per workbook, in any folders. A file holds the workbook's
JSON document and nothing else. The file name without .json is the workbook's key and its display
name, and the folders only keep the files tidy: moving a file changes nothing, and renaming one
deletes its workbook and creates another. Every file is checked at plan time, and the plan names
each file that fails. Null reads no directory.
DESC
  type        = string
  default     = null
}
