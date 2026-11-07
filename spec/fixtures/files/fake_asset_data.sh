#!/bin/sh
# Stands in for asset_data.py: SYMBOL OUTPUT [--since DATE].
case "$1" in
  NOPE) echo "HTTP Error 404" >&2; echo "No data found for symbol: NOPE" >&2; exit 3 ;;
  DOWN) echo "curl: (7) Failed to connect" >&2; exit 1 ;;
  # exec, so the runner's SIGTERM reaches sleep: an orphaned child would hold stderr open for 30s.
  SLOW) exec sleep 30 ;;
  NOFILE) exit 0 ;;
  RENAMED) printf 'Date,Price\n2024-01-02,1\n' > "$2"; exit 0 ;;
  BROKEN) printf 'Date,Open,High,Low,Close,Volume\n"2024-01-02,1,2,1,2,5\n' > "$2"; exit 0 ;;
  QUOTED) printf 'Date,Open,High,Low,Close,Volume,Dividends,Stock Splits,Currency\n2024-01-02,1,2,1,2,5,0,0,USD\n' > "$2"; exit 0 ;;
esac
day=2024-01-02
[ "$3" = "--since" ] && day="$4"
printf 'Date,Open,High,Low,Close,Volume,Dividends,Stock Splits\n%s 00:00:00-05:00,100.0,110.0,90.0,105.0,1000,0.5,2.0\n' "$day" > "$2"
