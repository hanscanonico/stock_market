# 0037 — A backup counts once it has been restored

- Status: Accepted
- Date: 2026-12-27

## Context

`bin/backup_db` wrote each night's dump straight to its final name. A dump cut short by a full disk or a stopped
container kept that name, nothing said when the backups stopped, and none had ever been restored. Listing a dump
(`pg_restore --list`) proves nothing: a dump cut at nine tenths, or damaged in the middle, lists without an error.

## Decision

- **Each dump is restored before it gets its name**, by the script itself, in a Postgres container of its own: same
  image as the live server, no network, 1 GB of memory and 2 CPUs, removed at the end. It takes about a minute and
  100 MB for a database of 1.3 GB. A dump that doesn't restore is deleted, and the older ones all stay.
- **The script leaves a row in `database_backups` for each good dump.** `DatabaseBackupCheckJob` looks each morning for
  one of the last 26 hours and alerts if there is none, whether the timer, Docker, the disk, the dump or the restore
  is to blame. `journalctl -u vantageledger-backup` on the host says which.
- **Only the primary database is saved.** The cache, queue and cable databases are made again empty: jobs that were
  waiting are lost, and the recurring ones start again by themselves.

## To restore one

On the host, in the app's folder. The first three commands touch nothing live, so the restored data can be looked at,
or a few rows copied, before the swap.

```sh
ls -lt ~/backups/vantageledger_*.dump | head
docker compose exec -T db createdb -U vantageledger vantageledger_restored
docker compose exec -T db pg_restore --exit-on-error -U vantageledger -d vantageledger_restored < ~/backups/<file>
```

To put it in place of the live one:

```sh
docker compose stop app
docker compose exec -T db psql -U vantageledger -d postgres \
  -c "ALTER DATABASE vantageledger RENAME TO vantageledger_before" \
  -c "ALTER DATABASE vantageledger_restored RENAME TO vantageledger"
docker compose run --rm app bin/rails db:migrate
docker compose start app
```

`vantageledger_before` stays until someone drops it. On a new machine, `docker compose up -d db` makes the empty
databases: restore straight into `vantageledger`, then run `bin/deploy`.

## Consequences

- A backup takes a minute and a half instead of half a minute, and writes the database's size to the disk once more.
- Stripe and the email service don't go back in time with the database. After a restore, compare the paying members with
  Stripe's list of subscriptions.
