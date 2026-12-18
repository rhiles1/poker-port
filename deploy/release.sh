#!/usr/bin/env bash
# Installed as the PokerportDeploy document. Accept only an immutable ECR digest.
set -euo pipefail
umask 077
export AWS_DEFAULT_REGION=us-east-2 AWS_PAGER=''
[[ ${1:?} =~ ^sha256:[a-f0-9]{64}$ ]]
exec 9>/run/pokerport-deploy.lock
flock -n 9
registry="$(aws sts get-caller-identity --query Account --output text).dkr.ecr.us-east-2.amazonaws.com"
image="$registry/pokerport@$1"
export DOCKER_CONFIG
DOCKER_CONFIG=$(mktemp -d)
trap 'rm -rf -- "$DOCKER_CONFIG"' EXIT
aws ecr get-login-password | docker login --username AWS --password-stdin "$registry"
docker pull "$image"
docker network inspect pokerport >/dev/null 2>&1 || docker network create pokerport

healthy() {
  for attempt in {1..30}; do
    if [[ $(curl -fsS --max-time 2 http://127.0.0.1:8081/healthz 2>/dev/null) == ok ]] &&
       curl -fsS --max-time 3 http://127.0.0.1:8081/ | grep -q '<title>Pokerport</title>'; then
      return 0
    fi
    sleep 1
  done
  return 1
}

old=''
if docker container inspect pokerport-previous >/dev/null 2>&1; then
  echo 'Resolve previous interrupted rollout before deploying.' >&2
  exit 1
fi
if docker container inspect pokerport >/dev/null 2>&1; then
  old=$(docker container inspect pokerport | python3 -c 'import json,sys; print(json.load(sys.stdin)[0]["Config"]["Image"])')
  [[ $old == "$registry/pokerport@sha256:"* ]]
  if [[ $old == "$image" ]] && healthy; then exit 0; fi
  docker rename pokerport pokerport-previous
  docker stop pokerport-previous
fi
if docker run --detach --name pokerport --network pokerport --restart unless-stopped \
    --publish 127.0.0.1:8081:8080 --memory 256m --memory-swap 256m --cpus 0.65 --pids-limit 192 \
    --read-only --tmpfs /tmp:rw,nosuid,nodev,size=32m --cap-drop ALL --security-opt no-new-privileges \
    --log-opt max-size=4m --log-opt max-file=2 "$image" && healthy; then
  if [[ -n $old ]]; then
    docker rm pokerport-previous
    docker image rm "$old" || true
  fi
  echo "Healthy Pokerport release $1"
else
  docker rm -f pokerport || true
  if [[ -n $old ]]; then
    docker rename pokerport-previous pokerport
    docker start pokerport
    healthy
  fi
  exit 1
fi
