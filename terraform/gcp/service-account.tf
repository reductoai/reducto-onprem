resource "google_service_account" "reducto" {
  account_id   = var.reducto_service_account_name
  display_name = "Reducto Service Account"
  project      = var.project_id

  depends_on = [google_project_service.services]
}

resource "google_storage_bucket_iam_member" "gcs_object_admin" {
  bucket = google_storage_bucket.private_bucket.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.reducto.email}"
}

resource "google_project_iam_member" "vertex_ai" {
  project = var.project_id
  role    = "roles/aiplatform.user"
  member  = "serviceAccount:${google_service_account.reducto.email}"
}

resource "google_storage_hmac_key" "s3_compatible_key" {
  service_account_email = google_service_account.reducto.email
}

resource "google_service_account_key" "reducto" {
  service_account_id = google_service_account.reducto.name
}

locals {
  # google_service_account_key.private_key is base64-encoded JSON.
  # base64decode() gives us back the raw JSON text. The release module passes this
  # through the chart-managed Secret, so it never appears as a literal value in a
  # Deployment or Pod spec.
  service_account_key = base64decode(google_service_account_key.reducto.private_key)
}
