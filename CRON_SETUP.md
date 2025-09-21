# Daily Stock Update - Cron Setup Guide

This guide explains how to set up automatic daily stock updates using Sidekiq and cron.

## Overview

The system consists of:
1. **Sidekiq** - Background job processor
2. **DailyStockUpdateJob** - Queues individual stock update jobs
3. **StockUpdateJob** - Updates individual stocks using the `import_stock` rake task
4. **Cron job** - Triggers the daily update at 9pm

## Prerequisites

### 1. Install Redis
Sidekiq requires Redis. Install it based on your system:

**macOS (using Homebrew):**
```bash
brew install redis
brew services start redis
```

**Ubuntu/Debian:**
```bash
sudo apt update
sudo apt install redis-server
sudo systemctl start redis-server
sudo systemctl enable redis-server
```

### 2. Verify Redis is Running
```bash
redis-cli ping
# Should return: PONG
```

## Setup Instructions

### 1. Start Sidekiq
In a separate terminal, start the Sidekiq worker:
```bash
cd /Users/hanscanonico/Projets/stock_market
bundle exec sidekiq
```

### 2. Set up Cron Job
Add this line to your crontab to run daily at 9pm:

```bash
crontab -e
```

Add this line:
```
0 21 * * * /Users/hanscanonico/Projets/stock_market/bin/daily_stock_update
```

**Alternative cron times:**
- `0 21 * * *` - Daily at 9pm
- `0 21 * * 1-5` - Weekdays only at 9pm
- `0 21 * * 0` - Sundays only at 9pm

### 3. Verify Cron Job
Check your crontab:
```bash
crontab -l
```

## Testing

### Test the Rake Task
```bash
bundle exec rails data:daily_update
```

### Test Individual Stock Update
```bash
bundle exec rails runner "StockUpdateJob.perform_now(Stock.first.id)"
```

### Check Logs
- **Application logs:** `tail -f log/development.log`
- **Daily update logs:** `tail -f log/daily_update.log`
- **Sidekiq web UI:** Visit `http://localhost:4567` (if configured)

## How It Works

1. **Cron triggers** the daily update script at 9pm
2. **Script runs** `rails data:daily_update` rake task
3. **Rake task queues** `DailyStockUpdateJob`
4. **DailyStockUpdateJob** finds all stocks and queues individual `StockUpdateJob`s
5. **Each StockUpdateJob** runs `rails data:import_stock` for that specific stock
6. **Stock data is updated** incrementally (only new data since last update)

## Monitoring

### Check Job Status
```bash
# In Rails console
bundle exec rails console
> Sidekiq::Queue.new.size
> Sidekiq::Stats.new.processed
```

### View Failed Jobs
```bash
# In Rails console
> Sidekiq::DeadSet.new.size
> Sidekiq::DeadSet.new.each { |job| puts job.error_message }
```

## Troubleshooting

### Redis Connection Issues
```bash
# Check if Redis is running
redis-cli ping

# Check Redis logs
tail -f /usr/local/var/log/redis.log  # macOS
tail -f /var/log/redis/redis-server.log  # Linux
```

### Sidekiq Not Processing Jobs
```bash
# Check Sidekiq is running
ps aux | grep sidekiq

# Restart Sidekiq
pkill sidekiq
bundle exec sidekiq
```

### Cron Job Not Running
```bash
# Check cron service
sudo systemctl status cron  # Linux
sudo launchctl list | grep cron  # macOS

# Check cron logs
tail -f /var/log/cron  # Linux
tail -f /var/log/system.log  # macOS
```

## Production Considerations

For production deployment:

1. **Use systemd** instead of cron for better process management
2. **Configure Redis persistence** for data durability
3. **Set up monitoring** with tools like Sidekiq Pro or custom monitoring
4. **Use environment variables** for configuration
5. **Set up log rotation** for log files
6. **Configure Redis authentication** in production

## Environment Variables

Create a `.env` file (optional):
```
REDIS_URL=redis://localhost:6379/0
RAILS_ENV=production
```

## Manual Execution

If you need to trigger updates manually:

```bash
# Update all stocks now
bundle exec rails data:daily_update

# Update a specific stock
SYMBOL='AAPL' bundle exec rails data:import_stock

# Check what stocks exist
bundle exec rails runner "puts Stock.pluck(:symbol).join(', ')"
```
