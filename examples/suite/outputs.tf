output "ids" {
  description = "Map of workbook key to its id."
  value       = module.xdr_workbooks.ids
}

output "workbooks" {
  description = "Each workbook, with what Graph reports about it."
  value       = module.xdr_workbooks.workbooks
}
