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
