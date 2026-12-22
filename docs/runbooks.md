# Runbooks

What to do when each alert fires. Every alert email links here.
First stop for any alert: the **Observability Overview** dashboard in Grafana.
To get a shell on a server (no SSH needed): `aws ssm start-session --target <instance-id>`.

---

## InstanceDown

**Meaning:** Prometheus can't reach node-exporter on a server for 1+ minute.

1. Check the EC2 console: is the instance **running**, and do its status checks pass?
2. If it's running, open a session and check the exporter: `docker ps --filter name=node-exporter`.
3. If the container is stopped: `docker start node-exporter`, then check `docker logs node-exporter`.
4. If the instance is unreachable even through SSM, check the CloudWatch status-check alarm. Reboot from the console if the instance check is failing.
5. Confirm on Prometheus → **Status → Targets** that the target is back **UP**.

## HighCPU

**Meaning:** CPU above 80% for 2+ minutes.

1. In Grafana, check which instance it is and when it started. Does it line up with a deploy or a traffic spike on the app panels?
2. Open a session and find the process: `top -o %CPU` (or `ps aux --sort=-%cpu | head`).
3. If it's a runaway process, stop it. If it's real load, check whether app latency is also rising.
4. Sustained real load means more capacity: a larger instance type, or more instances behind a load balancer.
5. Afterward, note the cause and whether the 80% threshold is right.

## DiskSpaceLow

**Meaning:** A filesystem has been more than 90% full for 5+ minutes.

1. In Grafana's **Disk usage by mount** panel, find the mount and how fast it's growing.
2. Find what's using space: `sudo du -xh / --max-depth=2 | sort -h | tail -20`.
3. Usual suspects: Docker images and logs (`docker system df`, then `docker system prune` for unused images), and old logs in `/var/log`.
4. If Prometheus data is the cause, lower `--storage.tsdb.retention.time`.
5. If the growth is legitimate, increase the EBS volume size in Terraform and apply.

## AppDown

**Meaning:** Prometheus can't scrape the app's `/metrics` endpoint for 1+ minute.

1. Open a session on target-01 and run `docker ps -a --filter name=app`.
2. If the container exited, check why: `docker logs --tail 100 app`.
3. Restart it: `docker start app`. It also restarts automatically unless it was stopped on purpose.
4. If it's running but not answering: `curl -s localhost:5000/healthz`, and check the target security group still allows port 5000 from the monitor.
5. Confirm the alert sends a **RESOLVED** email.

## AppHighErrorRate

**Meaning:** More than 5% of requests have returned 5xx for 5+ minutes.

1. In Grafana's **Requests per second by status** panel, find which status codes and when they started.
2. Check the app logs for tracebacks: `docker logs --since 15m app`.
3. If it started right after a new image was deployed, roll back to the previous version tag.
4. If it's config-related (e.g. readiness failing), check the container's environment variables.

## AppHighLatency

**Meaning:** p95 latency above 500ms for 5+ minutes.

1. Check whether CPU or memory on target-01 is also high. Resource pressure is the usual cause.
2. Check whether traffic jumped on the requests-per-second panel.
3. If resources are fine, look for slow requests in the app logs.
4. Short term: restart the app or add capacity. Long term: profile the slow endpoint.

## CloudWatch: monitor-01 high CPU

**Meaning:** The monitoring server itself is above 90% CPU for 5 minutes. This alarm comes from CloudWatch, so it works even if Prometheus is the thing that's struggling.

1. Open a session on monitor-01 and run `docker stats --no-stream` to see which container is busy.
2. Prometheus is the usual culprit: too many targets or expensive queries. Restart it with `docker compose restart prometheus` in `/opt/stack/monitoring`.
3. If it keeps recurring, move to a larger instance type.

## CloudWatch: status check failed

**Meaning:** AWS's own health checks are failing for an instance (hardware, network, or OS not responding).

1. In the EC2 console, check whether the **system** check or the **instance** check is failing.
2. System check: stop and start the instance (not reboot), which moves it to healthy hardware.
3. Instance check: reboot. If that doesn't help, check the system log (Actions → Monitor and troubleshoot → Get system log).
4. Because both servers are defined in Terraform, replacing one is also an option: `terraform apply -replace=aws_instance.<name>`.
