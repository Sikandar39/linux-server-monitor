# Linux Server Health Monitoring & Automation System

A Bash-based tool that collects a practical health snapshot from an Ubuntu system. It reports CPU, memory, disk, uptime, and process information, checks configurable warning thresholds, and saves timestamped reports and a log.

Repository: https://github.com/Sikandar39/linux-server-monitor

## Problem Statement

Checking system health by hand means running several commands and gathering their results. This project puts those checks in one repeatable script and can run it on a Cron schedule.

## Project Objectives

- Display host, kernel, uptime, and load averages.
- Measure CPU utilization over a one-second sample.
- Report memory and root filesystem use.
- Warn when disk or memory use reaches a configured threshold.
- Show the processes currently using the most CPU.
- Save timestamped reports and append output to a log.
- Run automatically with Cron.

## Technologies

- Ubuntu Linux
- Bash
- Standard Linux tools: awk, df, free, ps, tee, and related utilities
- Cron
- Git and GitHub

## Project Structure

    linux-server-monitor/
    ├── config/
    │   └── monitor.conf
    ├── logs/
    │   └── .gitkeep
    ├── reports/
    │   └── .gitkeep
    ├── scripts/
    │   └── health_check.sh
    ├── .gitignore
    └── README.md

Generated report and log files are excluded from Git. The .gitkeep files preserve the empty output folders in the repository.

## Configuration

Edit config/monitor.conf to change the warning levels:

    DISK_WARNING_PERCENT=80
    MEMORY_WARNING_PERCENT=85

Each value must be a whole number from 1 to 100. Memory pressure is estimated from total memory minus available memory.

## Installation and Execution

Clone the repository and move into its folder:

    git clone https://github.com/Sikandar39/linux-server-monitor.git
    cd linux-server-monitor
    chmod 750 scripts/health_check.sh
    ./scripts/health_check.sh

The script prints a health snapshot and saves output to:

- reports/health_YYYYMMDD_HHMM.txt — one report file per minute; a repeat run in the same minute overwrites that file.
- logs/health.log — appended output from each run.

## Cron Scheduling

To run the monitor every 15 minutes, open the user crontab:

    crontab -e

Add a line using the full path to the script:

    */15 * * * * /absolute/path/to/linux-server-monitor/scripts/health_check.sh >/dev/null 2>&1

The script saves its own output to the report and log files, so the Cron command suppresses extra output.

## Features

- Hostname, kernel version, uptime, and load averages
- Overall CPU utilization from /proc/stat
- Memory summary and configurable warning
- Root disk summary and configurable warning
- Filesystem checks for / and /boot/efi when present
- Top five CPU-using processes
- Timestamped reports and an append-only log

## Testing Results

Manually checked on Ubuntu 26.04.1 LTS with GNU Bash 5.3.9:

- Bash syntax check passed.
- Direct script execution passed with exit code 0.
- CPU sampling, memory, and disk reporting passed.
- Report and log creation passed.
- Git ignore rules for generated files were verified.
- The 15-minute Cron schedule ran at 20:15 and 20:30 on 2026-12-21, confirmed in the Cron journal with matching report files.

Reported CPU, memory, and disk values are snapshots and will vary over time.

## Screenshots

![Linux server health check terminal output](screenshots/health-check.png)

## Learning Outcomes

- Bash variables, functions, conditions, loops, pipes, and redirection
- Linux process and resource monitoring
- File permissions and executable scripts
- Cron scheduling
- Git version control and ignored generated files

## Future Improvements

- Add ShellCheck and automated script tests.
- Add alerting when a threshold is exceeded.
- Explore Docker, GitHub Actions, and cloud deployment.
