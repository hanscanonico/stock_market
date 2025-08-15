import yfinance as yf

sp500 = yf.Ticker("^SP500TR")
data = sp500.history(period="max")
print(data.tail())  # last few rows

data.to_csv("sp500_data.csv")
print("Data saved as sp500_data.csv")
