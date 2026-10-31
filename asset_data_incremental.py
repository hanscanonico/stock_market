import yfinance as yf
import pandas as pd
from datetime import datetime, timedelta
import sys

def parse_latest_date(date_str):
    """
    Parse the latest date passed by the caller (YYYY-MM-DD).
    Returns 1970-01-01 when absent or unparseable, which triggers a full fetch.
    """
    if not date_str:
        return datetime(1970, 1, 1)
    try:
        return datetime.strptime(date_str, '%Y-%m-%d')
    except ValueError:
        print(f"Invalid date '{date_str}', fetching full history", file=sys.stderr)
        return datetime(1970, 1, 1)

def fetch_asset_data(symbol, start_date=None):
    """
    Fetch asset data from start_date to present
    """
    ticker = yf.Ticker(symbol)
    
    if start_date:
        # Use start parameter for precise date range
        start_str = start_date.strftime('%Y-%m-%d')
        print(f"Fetching data from {start_str} to present")
        data = ticker.history(start=start_str)
    else:
        period = "max"
        print("Fetching all historical data")
        data = ticker.history(period=period)
    
    return data

def main():
    if len(sys.argv) < 2:
        print("Usage: python asset_data_incremental.py <SYMBOL> [OUTPUT_FILE] [LATEST_DATE]", file=sys.stderr)
        print("Example: python asset_data_incremental.py AAPL aapl_data.csv 2024-01-15", file=sys.stderr)
        print("Example: python asset_data_incremental.py ^GSPC sp500_data.csv", file=sys.stderr)
        sys.exit(1)

    symbol = sys.argv[1]
    output_file = sys.argv[2] if len(sys.argv) > 2 else f"{symbol.replace('^', '').replace('.', '_').lower()}_data.csv"

    print(f"=== {symbol} Incremental Data Import ===")

    # The caller (Assets::UpdateService) passes the latest date already in the
    # database; without it the script fetches the full history.
    latest_date = parse_latest_date(sys.argv[3] if len(sys.argv) > 3 else None)
    print(f"Latest date from caller: {latest_date.strftime('%Y-%m-%d')}")
    
    # If we have recent data (within last 7 days), only fetch recent data
    if latest_date > datetime.now() - timedelta(days=7):
        print("Recent data found, fetching only last 30 days")
        start_date = datetime.now() - timedelta(days=30)
    else:
        # Fetch from latest date + 1 day to avoid duplicates
        start_date = latest_date + timedelta(days=1)
    
    # Only fetch if we need new data
    if start_date >= datetime.now():
        print("Database is up to date, no new data needed")
        return
    
    # Fetch the data
    data = fetch_asset_data(symbol, start_date)
    
    if data.empty:
        print("No new data available")
        return
    
    print(f"Fetched {len(data)} new records")
    print("Latest 5 rows:")
    print(data.tail())

    # Save to CSV
    data.to_csv(output_file)
    print(f"Incremental data saved as {output_file}")
    
    # Show date range
    print(f"Date range: {data.index.min().strftime('%Y-%m-%d')} to {data.index.max().strftime('%Y-%m-%d')}")

if __name__ == "__main__":
    main()
