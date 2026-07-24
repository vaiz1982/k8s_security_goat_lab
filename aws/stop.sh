#!/usr/bin/env bash
# Stops the lab instance and resizes it down to IDLE_INSTANCE_TYPE.
# Storage cost is unaffected by this - only compute billing stops.
set -euo pipefail

: "${AWS_REGION:?Set AWS_REGION (source .env first)}"
: "${AWS_INSTANCE_ID:?Set AWS_INSTANCE_ID (source .env first)}"
: "${IDLE_INSTANCE_TYPE:=t3.micro}"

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
  echo "Stopping instance..."
  aws ec2 stop-instances --region "$AWS_REGION" --instance-ids "$AWS_INSTANCE_ID" >/dev/null
  aws ec2 wait instance-stopped --region "$AWS_REGION" --instance-ids "$AWS_INSTANCE_ID"
elif [[ "$current_state" != "stopped" ]]; then
  echo "Instance is in transitional state '$current_state' - waiting..."
  aws ec2 wait instance-stopped --region "$AWS_REGION" --instance-ids "$AWS_INSTANCE_ID"
fi

current_type="$(aws ec2 describe-instances \
  --region "$AWS_REGION" \
  --instance-ids "$AWS_INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].InstanceType' \
  --output text)"

if [[ "$current_type" != "$IDLE_INSTANCE_TYPE" ]]; then
  echo "Resizing $current_type -> $IDLE_INSTANCE_TYPE (idle rate) ..."
  aws ec2 modify-instance-attribute \
    --region "$AWS_REGION" \
    --instance-id "$AWS_INSTANCE_ID" \
    --instance-type "{\"Value\": \"$IDLE_INSTANCE_TYPE\"}"
else
  echo "Already sized as $IDLE_INSTANCE_TYPE."
fi

echo ""
echo "Instance stopped. Compute billing is now \$0/hr until next start.sh."
echo "EBS storage cost continues regardless of instance type or state."
