# Backups

## Postgres

AWS RDS retains automated backups for seven days and creates a final snapshot on
destroy. GCP Cloud SQL currently disables managed backups by default. Review
both defaults against the customer's RPO/RTO before deployment.

On GCP, edit `terraform/gcp/sql.tf` or add a tfvar for the backup configuration block. Documented patterns:

- Nightly full + 7-day point-in-time recovery (default managed setting)
- Cross-region disaster recovery replica (Cloud SQL HA + read replica)

## Object storage

The Reducto GCS/S3 bucket has a lifecycle rule that deletes objects after 1 day, matching Reducto's short-lived intermediate artifact model. If you retain output documents long-term, remove the lifecycle rule and set an explicit storage class / retention policy.

## Managed Redis queues

When managed Redis is enabled, all three clouds use a no-eviction policy:
AWS ElastiCache and GCP Memorystore set `maxmemory-policy = noeviction`, and
Azure Managed Redis sets `eviction_policy = NoEviction`. Memory pressure must
not silently evict queued work. At the memory limit, writes that need more
memory fail instead; monitor memory utilization, queue backlog, and write
errors, and increase capacity before the instance fills.

This policy does not provide persistence, backups, or protection from explicit
deletion or expiry. Include the managed Redis service in the deployment's
recovery plan when Redis-backed queues are enabled. Redis remains opt-in;
deployments with it disabled create no cache resources or parameter groups.

Existing Redis-enabled deployments must review a saved plan before applying
the policy change. AWS adds a custom parameter group if one is not already
managed, while GCP and Azure update their eviction settings. Stop on any
unexpected cache replacement, credential rotation, or destruction.

## Cluster state

The Reducto workloads keep durable data outside their pods in Postgres and
object storage, plus managed Redis when Redis-backed queues are enabled.
Preserve these services and their data during a cluster rebuild; a full
`terraform destroy` also targets the data services and is not a safe way to
rebuild only the cluster.
