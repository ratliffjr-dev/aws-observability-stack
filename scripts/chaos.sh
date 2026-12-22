#!/usr/bin/env bash
# Break things on purpose to prove the alerts work. Runs commands on the servers through
# SSM (no SSH). Run from the repo root after `terraform apply`.
#
#   ./scripts/chaos.sh cpu          # max out target-01's CPU for 5 min  -> HighCPU fires (~3 min)
#   ./scripts/chaos.sh app-down     # stop the app container             -> AppDown fires (~1-2 min)
#   ./scripts/chaos.sh app-up       # start it again                     -> AppDown resolves
#   ./scripts/chaos.sh cloudwatch   # force the CloudWatch alarm         -> SNS email from CloudWatch
set -euo pipefail

tf() { terraform -chdir=terraform output -raw "$1"; }
REGION=$(terraform -chdir=terraform console <<< 'var.aws_region' | tr -d '"')

run_on() {   # run_on <instance-id> <shell command>
  local id="$1" cmd="$2"
  aws ssm send-command --region "$REGION" --instance-ids "$id" \
    --document-name AWS-RunShellScript \
    --parameters "$(python3 -c 'import json,sys; print(json.dumps({"commands": [sys.argv[1]]}))' "$cmd")" \
    --query Command.CommandId --output text
}

case "${1:-}" in
  cpu)
    run_on "$(tf target_instance_id)" \
      "command -v stress-ng >/dev/null && stress-ng --cpu 0 --timeout 300s || timeout 300 sh -c 'for i in \$(seq \$(nproc)); do yes >/dev/null & done; wait'"
    echo "CPU stress started on target-01 for 5 minutes. Watch Grafana; HighCPU fires after ~2-3 minutes."
    ;;
  app-down)
    run_on "$(tf target_instance_id)" "docker stop app"
    echo "App stopped. AppDown fires after ~1-2 minutes. Restore with: $0 app-up"
    ;;
  app-up)
    run_on "$(tf target_instance_id)" "docker start app"
    echo "App started. AppDown resolves within a few minutes (you get a RESOLVED email)."
    ;;
  cloudwatch)
    aws cloudwatch set-alarm-state --region "$REGION" --alarm-name "$(tf monitor_cpu_alarm_name)" \
      --state-value ALARM --state-reason "Manual test of the CloudWatch -> SNS -> email path"
    echo "CloudWatch alarm forced to ALARM. Check your email; it returns to OK at its next evaluation."
    ;;
  *)
    sed -n '2,9p' "$0"; exit 1 ;;
esac
