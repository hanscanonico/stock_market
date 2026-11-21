# frozen_string_literal: true

require "rails_helper"

RSpec.describe PriceSources::YahooComparisonService do
  include ActiveSupport::Testing::TimeHelpers

  let(:http) { PriceSources::FakeYahooHttp.new }
  let(:python) { PriceSources::InMemory.new }
  let(:replayed) { {} }
  let(:replay) { ->(symbol:, **) { replayed.fetch(symbol) } }
  let(:directory) { Pathname(Dir.mktmpdir) }
  let(:pg_rows) { PriceSources::YahooChartRowsService.call(yahoo_chart("pg_dividend"), now: yahoo_now("pg_dividend")) }

  after { FileUtils.rm_rf(directory) }

  def compare(*symbols, at: yahoo_now("pg_dividend"))
    travel_to(at) do
      described_class.call(symbols: symbols, python: python, http: http, replay: replay, directory: directory, pause: 0)
    end
  end

  def result_for(symbol)
    directory.join("results.jsonl").readlines.map { |line| JSON.parse(line) }.reverse.find { |result| result["symbol"] == symbol }
  end

  def answer_pg(python_rows: pg_rows, replayed_rows: pg_rows)
    http.answer("PG", status: 200, body: yahoo_body("pg_dividend"))
    replayed["PG"] = { outcome: "ROWS", rows: replayed_rows }
    python.add_rows("PG", python_rows)
  end

  def with_close(rows, date, close)
    rows.map { |row| row[:date] == date ? row.merge(close: close) : row }
  end

  context "with the same rows from yfinance, live and on the adapter's answer" do
    before { answer_pg }

    it "calls the symbol clean" do
      compare("PG")
      expect(result_for("PG")).to include("verdict" => "clean", "replay" => "identical", "python_rows" => 10,
                                          "ruby_rows" => 10)
    end
  end

  context "with yfinance reading the adapter's answer differently" do
    before { answer_pg(replayed_rows: with_close(pg_rows, Date.new(2026, 10, 19), 156.65)) }

    it "reports the first row they part on" do
      compare("PG")
      expect(result_for("PG")).to include("verdict" => "different",
                                          "replay" => "mismatch: 2026-10-19 close 156.65 vs 156.6529541015625")
    end
  end

  context "with a live yfinance answer that drifts as much as Yahoo's own answers do" do
    before { answer_pg(python_rows: with_close(pg_rows, Date.new(2026, 10, 19), 156.6529541015625 * (1 + 1e-7))) }

    it "calls the symbol clean" do
      compare("PG")
      expect(result_for("PG")["verdict"]).to eq("clean")
    end
  end

  context "with a live yfinance answer that drifts further" do
    before { answer_pg(python_rows: with_close(pg_rows, Date.new(2026, 10, 19), 156.8)) }

    it "calls the symbol different" do
      compare("PG")
      expect(result_for("PG")).to include("verdict" => "different", "drifted_rows" => 1)
    end
  end

  context "with a date only the adapter stores" do
    before { answer_pg(python_rows: pg_rows.drop(1)) }

    it "reports it as extra" do
      compare("PG")
      expect(result_for("PG")).to include("verdict" => "different", "extra" => ["2026-10-19"], "missing" => [])
    end

    it "lists the symbol in the report" do
      compare("PG")
      expect(directory.join("report.md").read).to include("| PG | different | identical |")
    end
  end

  context "with a symbol neither side has data for" do
    before { http.answer("NOPE", status: 404, body: yahoo_body("dead_symbol")) }

    it "calls it clean" do
      compare("NOPE")
      expect(result_for("NOPE")).to include("verdict" => "clean", "python" => "NoDataError", "ruby" => "NoDataError")
    end
  end

  context "with a request Yahoo turns away" do
    before do
      answer_pg
      http.answer("PG", status: 429, body: "Too Many Requests")
    end

    it "marks the symbol for a retry" do
      compare("PG")
      expect(result_for("PG")).to include("verdict" => "retry", "ruby_message" => "PG: Yahoo answered 429")
    end

    it "compares it again on the next run, while a settled symbol is left alone" do
      http.answer("NOPE", status: 404, body: yahoo_body("dead_symbol"))
      compare("PG", "NOPE")
      answer_pg
      compare("PG", "NOPE")
      expect([result_for("PG")["verdict"], http.requests.count { |request| request[:symbol] == "NOPE" }])
        .to eq(["clean", 1])
    end
  end

  context "during the nightly import" do
    before { answer_pg }

    it "compares nothing, so the two never share Yahoo's rate limit" do
      summary = compare("PG", at: Time.utc(2026, 11, 8, 3))
      expect([http.requests, summary[:stopped]]).to eq([[], true])
    end
  end

  context "during the morning catch-up" do
    before { answer_pg }

    it "compares nothing" do
      summary = compare("PG", at: Time.utc(2026, 11, 8, 10, 30))
      expect([http.requests, summary[:stopped]]).to eq([[], true])
    end
  end
end
