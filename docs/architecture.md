# Architecture

The Terraform root composes local wrappers for VPC, EKS, IAM, IRSA, and optional Grafana. VPC and EKS wrap pinned upstream Terraform modules. The network has public/private subnets across two availability zones and a single NAT gateway, a cost/availability trade-off rather than multi-AZ outbound resilience.

EKS has private endpoint access and explicitly CIDR-restricted public endpoint access. Fargate profiles select the default, monitoring, and relevant kube-system workloads. The root installs the AWS Load Balancer Controller through Helm; Grafana is installed only when both admin secret ARNs are supplied.

Grafana defaults to ClusterIP with no ingress. Optional public ingress requires HTTPS and a valid region-matching ACM ARN. Its configured CloudWatch datasource uses a dedicated IRSA role. The deployment configures the data source and leaves dashboard provisioning to operators. No SNS routing or EFS storage is implemented.

Terraform's Kubernetes and Helm providers need access to the EKS API during real operations. Root provisioning and in-cluster installation are coupled; a successful local validation does not prove a one-shot clean-account deployment. CI uses mocked providers and does not connect to a cluster or deploy resources.

Some names and namespaces are shared/fixed. `ENV` alone does not create isolation; account boundaries, backend state, IAM names, cluster identity, and namespace ownership need deliberate review for multiple stacks. This implementation does not provide a full microservice delivery platform or automated CD.
