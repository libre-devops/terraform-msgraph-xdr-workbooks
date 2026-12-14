module "xdr_workbooks" {
  source = "../.."

  # The smallest valid call: one workbook, picked up from the workbooks directory. Its file name is
  # its key and its display name, and its id is worked out from that name.
  workbooks_dir = "${path.module}/workbooks"
}
