variable "existing_workbook_id" {
  description = "The GUID of a workbook already in the tenant, to take over: the first apply replaces its name and content. Null takes over nothing, so the example applies anywhere."
  type        = string
  default     = null
}
