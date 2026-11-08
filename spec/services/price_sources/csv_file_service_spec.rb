# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceSources::CsvFileService do
  let(:dir) { Dir.mktmpdir }
  let(:path) { File.join(dir, "prices.csv") }

  after { FileUtils.rm_rf(dir) }

  def fetch(content, since: nil)
    File.write(path, content)
    described_class.new(path).fetch(symbol: "AAPL", since: since)
  end

  it "parses the columns Yahoo's export uses" do
    rows = fetch(<<~CSV)
      Date,Open,High,Low,Close,Volume,Dividends,Stock Splits,Capital Gains
      2024-01-02 00:00:00-05:00,100.0,110.0,90.0,105.0,1000.4,0.5,2.0,0.0
    CSV

    expect(rows).to eq([{ date: Date.new(2024, 1, 2), open: 100.0, high: 110.0, low: 90.0, close: 105.0,
                          volume: 1000, dividends: 0.5, stock_splits: 2.0 }])
  end

  it "accepts any header casing" do
    rows = fetch("DATE,OPEN,HIGH,LOW,CLOSE,VOLUME,STOCK_SPLITS\n2024-01-02,1,2,1,2,5,3\n")

    expect(rows.sole).to include(date: Date.new(2024, 1, 2), close: 2.0, volume: 5, stock_splits: 3.0)
  end

  it "defaults dividends and splits to zero" do
    rows = fetch("Date,Open,High,Low,Close,Volume\n2024-01-02,1,2,1,2,5\n")

    expect(rows.sole).to include(dividends: 0.0, stock_splits: 0.0)
  end

  it "leaves an unparseable value empty instead of coercing it to zero" do
    rows = fetch("Date,Open,High,Low,Close,Volume\nnot-a-date,N/A,2,1,2,5\n")

    expect(rows.sole).to include(date: nil, open: nil)
  end

  it "reads day-first and US dates" do
    rows = fetch("Date,Open,High,Low,Close,Volume\n01/31/2024,1,2,1,2,5\n31/01/2024,1,2,1,2,5\n")

    expect(rows.pluck(:date)).to eq([Date.new(2024, 1, 31), Date.new(2024, 1, 31)])
  end

  it "reads a two-digit year in a free-form date as this century" do
    rows = fetch("Date,Open,High,Low,Close,Volume\nJan 2 24,1,2,1,2,5\n")

    expect(rows.sole[:date]).to eq(Date.new(2024, 1, 2))
  end

  it "returns the whole file whatever the since date" do
    rows = fetch("Date,Open,High,Low,Close,Volume\n2024-01-02,1,2,1,2,5\n", since: Date.new(2026, 1, 1))

    expect(rows.size).to eq(1)
  end

  it "rejects a file missing required columns" do
    expect { fetch("Date,Open\n2024-01-02,1\n") }
      .to raise_error(ArgumentError, "Missing required columns: high, low, close")
  end

  it "rejects an empty file" do
    expect { fetch("") }.to raise_error(ArgumentError, /Missing required columns/)
  end

  it "rejects a file that does not exist" do
    expect { described_class.new("/nonexistent/path.csv").fetch(symbol: "AAPL", since: nil) }
      .to raise_error(ArgumentError, "File not found: /nonexistent/path.csv")
  end

  it "names the file as its source" do
    expect(described_class.new(path).name_for("AAPL")).to eq("csv")
  end
end
