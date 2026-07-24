# EC2 lifecycle scripts

Two scripts that resize + start / stop + resize your lab instance, so you
only pay `t3.xlarge` compute rates while actually running the lab, and
`t3.micro` rates (or fully stopped = $0 compute) the rest of the time.

Storage (EBS) cost is unaffected by instance type - it's billed on GB
regardless of whether the instance is running, stopped, t3.micro, or
t3.xlarge. Resizing only changes the compute rate.

## One-time setup

1. Install AWS CLI and configure credentials (`aws configure`).
2. Launch your instance once manually (Ubuntu 22.04 LTS or Amazon Linux
   2023 AMI, 50GB gp3), note its Instance ID.
3. Fill these into `.env`:
   ```
   AWS_REGION=us-east-1
   AWS_INSTANCE_ID=i-xxxxxxxxxxxxxxxxx
   RUNNING_INSTANCE_TYPE=t3.xlarge
   IDLE_INSTANCE_TYPE=t3.micro
   ```

## Usage

```bash
source .env
./aws/start.sh   # resizes to RUNNING_INSTANCE_TYPE, starts, prints public IP
# ... do your lab work, ssh in, run the goat scripts ...
./aws/stop.sh    # stops, then resizes to IDLE_INSTANCE_TYPE
```

`start.sh` and `stop.sh` are idempotent - safe to run even if the instance
is already in the target state.
