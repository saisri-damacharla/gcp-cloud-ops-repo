#!/usr/bin/env bash
set -euo pipefail

# Get outputs from Terraform
PROJECT_ID=$(terraform -chdir=terraform/infra output -raw project_id)
REGION=$(terraform -chdir=terraform/infra output -raw region)
REPO="ops-images"
CLUSTER_NAME=$(terraform -chdir=terraform/infra output -raw cluster_name)

# Build and push using Cloud Build
gcloud builds submit --config=cloudbuild/cloudbuild.yaml \
  --substitutions=_REGION=${REGION},_REPO=${REPO},_PROJECT_ID=${PROJECT_ID}

# Add this after gcloud builds submit
export PROJECT_ID REGION REPO
envsubst < k8s/deployment-publisher.yaml > k8s/deployment-publisher-resolved.yaml
envsubst < k8s/deployment-worker.yaml > k8s/deployment-worker-resolved.yaml

# Get cluster credentials
gcloud container clusters get-credentials "$CLUSTER_NAME" --region "$REGION" --project "$PROJECT_ID"

# Deploy Kubernetes manifests
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/service-accounts.yaml
kubectl apply -f k8s/rbac.yaml
kubectl apply -f k8s/deployment-publisher-resolved.yaml
kubectl apply -f k8s/service-publisher.yaml
kubectl apply -f k8s/hpa-publisher.yaml
kubectl apply -f k8s/deployment-worker-resolved.yaml

echo "Deployment complete!"
echo "Get service IP with: kubectl get svc -n ops-demo"