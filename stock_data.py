import yfinance as yf
import pandas as pd
import sys
from datetime import datetime

def download_stock_data(symbol, output_file=None):
    """
    Download stock data for a given symbol
    """
    if not output_file:
        # Generate filename from symbol
        clean_symbol = symbol.replace('^', '').replace('.', '_').lower()
        output_file = f"{clean_symbol}_data.csv"
    
    print(f"Downloading data for {symbol}...")
    
    try:
        ticker = yf.Ticker(symbol)
        data = ticker.history(period="max")
        
        if data.empty:
            print(f"No data found for symbol: {symbol}")
            return False
        
        print(f"Downloaded {len(data)} records")
        print("Latest 5 rows:")
        print(data.tail())
        
        # Save to CSV
        data.to_csv(output_file)
        print(f"Data saved as {output_file}")
        
        # Show date range
        print(f"Date range: {data.index.min().strftime('%Y-%m-%d')} to {data.index.max().strftime('%Y-%m-%d')}")
        
        return True
        
    except Exception as e:
        print(f"Error downloading data for {symbol}: {e}")
        return False

def main():
    if len(sys.argv) < 2:
        print("Usage: python stock_data.py <SYMBOL> [OUTPUT_FILE]")
        print("Example: python stock_data.py AAPL aapl_data.csv")
        print("Example: python stock_data.py ^GSPC sp500_data.csv")
        print("Example: python stock_data.py MSFT")
        sys.exit(1)
    
    symbol = sys.argv[1]
    output_file = sys.argv[2] if len(sys.argv) > 2 else None
    
    success = download_stock_data(symbol, output_file)
    sys.exit(0 if success else 1)

if __name__ == "__main__":
    main()
