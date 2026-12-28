# 0043 — A copy of each backup leaves the machine, and a new machine has its steps written

- Status: Accepted
- Date: 2026-12-28

## Context

The server has one disk, which holds the database and its 14 backups (ADR 0037). If it dies, so do the accounts, their
watchlists and alerts, and the Arena's whole ledger. Prices can be fetched again. The settings in `.env` were on that
disk alone too, and nothing said how to start again.

## Decision

- **Once `.env` names a bucket, `bin/backup_db` sends each backup there** with `bin/copy_backup`, after it has been
  restored and counts. Any storage that speaks S3 will do. Cloudflare's R2 is the first choice: the whole site already
  goes through Cloudflare, so no other company gets to hold the members' data, and seven copies fit in its free 10 GB.
- **One copy for each day of the week**, replaced a week later. Nothing ever has to be deleted: the bucket doesn't grow,
  and the last seven copies stay however long it takes someone to need them.
- **The storage compares each file with its checksum, and `DatabaseBackupCheckJob` alerts** in the morning if last
  night's backup has no copy.
- **We don't encrypt the copies ourselves.** The bucket is private, and a passphrase that got lost would lose them all.

## To switch it on

1. In Cloudflare, under R2: a bucket without public access, in the EU's jurisdiction, which can't be chosen later. Then
   an API token with "Object Read & Write" on that bucket alone: Cloudflare shows its two keys once.
2. In the server's `.env`: `BACKUP_COPY_URL=https://<account>.eu.r2.cloudflarestorage.com/<bucket>`,
   `BACKUP_COPY_KEY_ID` and `BACKUP_COPY_SECRET`. For another storage than R2, its region too, in `BACKUP_COPY_REGION`.
3. On the server: `bin/backup_db`, whose last line must start with "Copied to", then `docker compose up -d app`, so that
   the check knows.
4. On the privacy page, say that Cloudflare also keeps a copy of the backups.

## To start again on a new machine

The names and paths below are those of the backup's timer and of the deploy job.

1. As a user named `mini-pc`, install `git`, `curl`, `jq` and Docker with its compose plugin. Then
   `sudo usermod -aG docker mini-pc`, log in again, and
   `git clone https://github.com/hanscanonico/stock_market ~/Documents/stock_market`.
2. In that folder, copy `.env.example` to `.env` and fill it in: it says where each value comes from. Only
   `RAILS_MASTER_KEY` can't be made again. It opens the credentials, which hold Stripe's keys, and a developer's machine
   has it in `config/credentials/production.key`.
3. Fetch the newest copy and restore it. The copies are named from `Mon` to `Sun`: `--head` in place of `--output …` tells
   the date of one. `curl` asks for the secret. For another storage than R2, its region replaces `auto`.

   ```sh
   curl --fail --aws-sigv4 aws:amz:auto:s3 --user '<key id>' \
     --output ~/newest.dump '<BACKUP_COPY_URL>/vantageledger_Mon.dump'
   docker compose up -d db
   until docker compose exec -T db pg_isready --host 127.0.0.1; do sleep 1; done
   docker compose exec -T db pg_restore --single-transaction -U vantageledger -d vantageledger < ~/newest.dump
   ```

   A new database first starts for itself alone, to make the other databases, then starts again: hence the wait.
4. `bin/deploy --no-pull` builds the app, fills the other databases with their tables and opens the tunnel.
5. For the next backups: `sudo cp deploy/systemd/* /etc/systemd/system/`, then
   `sudo systemctl enable --now vantageledger-backup.timer`.
6. For the next deploys: `bin/setup_runner`, whose first lines say how to get its token.
7. Compare the paying members with Stripe's list of subscriptions, which doesn't go back in time with the database.

## Consequences

- Until a bucket is named, the backups undo a mistake, not the loss of the machine.
- What happened since the last night is lost with the disk.
- The steps for a new machine were never followed from end to end. The restore was tried on its own on 2026-12-27, and
  the deploy runs every day.
