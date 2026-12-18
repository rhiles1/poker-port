#!/usr/bin/env bash
set -euo pipefail
[[ ${GITHUB_SHA:?} =~ ^[a-f0-9]{40}$ && ${INSTANCE:?} =~ ^i-[a-f0-9]+$ && ${AWS_REGION:?} == us-east-2 ]]
registry="$(aws sts get-caller-identity --query Account --output text).dkr.ecr.$AWS_REGION.amazonaws.com"
image="$registry/pokerport:$GITHUB_SHA"
digest() {
  aws ecr describe-images --repository-name pokerport --image-ids "imageTag=$GITHUB_SHA" \
    --query 'imageDetails[0].imageDigest' --output text
}
if ! ref=$(digest 2>/dev/null); then
  docker build --platform linux/amd64 -t "$image" .
  aws ecr get-login-password | docker login --username AWS --password-stdin "$registry"
  trap 'docker logout "$registry" >/dev/null' EXIT
  docker push "$image"
  ref=$(digest)
fi
[[ $ref =~ ^sha256:[0-9a-f]{64}$ ]]
command_id=$(aws ssm send-command --instance-ids "$INSTANCE" --document-name PokerportDeploy \
  --parameters "Digest=$ref" --query Command.CommandId --output text)
echo "Deploying $ref via $command_id"
for attempt in {1..75}; do
  sleep 5
  status=$(aws ssm get-command-invocation --instance-id "$INSTANCE" --command-id "$command_id" --query Status --output text)
  case "$status" in
    Success) echo "Verified $GITHUB_SHA on the origin"; exit 0 ;;
    Pending|InProgress|Delayed) continue ;;
    *) echo "Deployment $status. Inspect $command_id in Systems Manager."; exit 1 ;;
  esac
done
echo "Timed out waiting for $command_id"
exit 1
