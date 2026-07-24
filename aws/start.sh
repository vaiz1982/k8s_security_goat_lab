#!/usr/bin/env bash
# Resizes the lab instance up to RUNNING_INSTANCE_TYPE and starts it.
# Prints the public IP once it's reachable.
set -euo pipefail

: "${AWS_REGION:?Set AWS_REGION (source .env first)}"
: "${AWS_INSTANCE_ID:?Set AWS_INSTANCE_ID (source .env first)}"
: "${RUNNING_INSTANCE_TYPE:=t3.xlarge}"

state() {
  aws ec2 describe-instances \
    --region "$AWS_REGION" \
    --instance-ids "$AWS_INSTANCE_ID" \
    --query 'Reservations[0].Instances[0].State.Name' \
    --output text
}

current_state="$(state)"
echo "Current state: $current_state"

if [[ "$current_state" == "running" ]]; then
  echo "Already running."
else
  if [[ "$current_state" != "stopped" ]]; then
    echo "Instance is in '$current_state' state - waiting for it to fully stop first..."
    aws ec2 wait instance-stopped --region "$AWS_REGION" --instance-ids "$AWS_INSTANCE_ID"
  fi

  current_type="$(aws ec2 describe-instances \
    --region "$AWS_REGION" \
    --instance-ids "$AWS_INSTANCE_ID" \
    --query 'Reservations[0].Instances[0].InstanceType' \
    --output text)"

  if [[ "$current_type" != "$RUNNING_INSTANCE_TYPE" ]]; then
    echo "Resizing $current_type -> $RUNNING_INSTANCE_TYPE ..."
    aws ec2 modify-instance-attribute \
      --region "$AWS_REGION" \
      --instance-id "$AWS_INSTANCE_ID" \
      --instance-type "{\"Value\": \"$RUNNING_INSTANCE_TYPE\"}"
  else
    echo "Already sized as $RUNNING_INSTANCE_TYPE."
  fi

  echo "Starting instance..."
  aws ec2 start-instances --region "$AWS_REGION" --instance-ids "$AWS_INSTANCE_ID" >/dev/null
  aws ec2 wait instance-running --region "$AWS_REGION" --instance-ids "$AWS_INSTANCE_ID"
fi

public_ip="$(aws ec2 describe-instances \
  --region "$AWS_REGION" \
  --instance-ids "$AWS_INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].PublicIpAddress' \
  --output text)"

echo ""
echo "Instance running as $RUNNING_INSTANCE_TYPE."
echo "Public IP: $public_ip"
echo "SSH: ssh ubuntu@${public_ip}"
