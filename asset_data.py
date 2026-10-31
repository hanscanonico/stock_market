import yfinance as yf
from yfinance.exceptions import YFPricesMissingError, YFTzMissingError
import pandas as pd
import sys
from datetime import datetime

NO_DATA_EXIT_CODE = 3  # keep in sync with Assets::PythonScriptRunnerService
CONTROL_SYMBOL = "^GSPC"
YAHOO_NO_DATA_REASON = "No data found"

def yahoo_is_healthy():
    try:
        if yf.Ticker(CONTROL_SYMBOL).history(period="5d", raise_errors=True).empty:
            raise ValueError("empty response")
        return True
    except Exception as e:
        print(f"{CONTROL_SYMBOL} failed too: {e}", file=sys.stderr)
        return False

def no_data_is_proven(error):
    # yfinance raises this for a Yahoo 5xx too and hides the response, so only a healthy control proves it.
    if isinstance(error, YFTzMissingError):
        return yahoo_is_healthy()
    return isinstance(error, YFPricesMissingError) and YAHOO_NO_DATA_REASON in str(error)

def download_asset_data(symbol, output_file=None):
    """
    Returns the process exit code
    """
    if not output_file:
        # Generate filename from symbol
        clean_symbol = symbol.replace('^', '').replace('.', '_').lower()
        output_file = f"{clean_symbol}_data.csv"
    
    print(f"Downloading data for {symbol}...")
    
    try:
        ticker = yf.Ticker(symbol)
        # Without raise_errors yfinance also returns an empty frame for an outage, which isn't "no data".
        data = ticker.history(period="max", raise_errors=True)

        if data.empty:
            print(f"Error downloading data for {symbol}: empty response", file=sys.stderr)
            return 1

        print(f"Downloaded {len(data)} records")
        print("Latest 5 rows:")
        print(data.tail())

        # Save to CSV
        data.to_csv(output_file)
        print(f"Data saved as {output_file}")
        
        # Show date range
        print(f"Date range: {data.index.min().strftime('%Y-%m-%d')} to {data.index.max().strftime('%Y-%m-%d')}")
        
        return 0

    except Exception as e:
        if no_data_is_proven(e):
            print(f"No data found for symbol: {symbol}", file=sys.stderr)
            return NO_DATA_EXIT_CODE

        print(f"Error downloading data for {symbol}: {e}", file=sys.stderr)
        return 1

def main():
    if len(sys.argv) < 2:
        print("Usage: python asset_data.py <SYMBOL> [OUTPUT_FILE]", file=sys.stderr)
        print("Example: python asset_data.py AAPL aapl_data.csv", file=sys.stderr)
        print("Example: python asset_data.py ^GSPC sp500_data.csv", file=sys.stderr)
        print("Example: python asset_data.py MSFT", file=sys.stderr)
        sys.exit(1)
    
    symbol = sys.argv[1]
    output_file = sys.argv[2] if len(sys.argv) > 2 else None
    
    sys.exit(download_asset_data(symbol, output_file))

if __name__ == "__main__":
    main()
