variable "name" {
  description = "Repository name."
  type        = string
}

variable "keep_images" {
  description = "How many images to keep."
  type        = number
  default     = 20
}

variable "force_delete" {
  description = "Allow `terraform destroy` to delete the repo even if it holds images (handy for a dev account)."
  type        = bool
  default     = true
}
