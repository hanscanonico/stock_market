# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/migrate/20261225190000_shorten_names_of_european_stocks")

RSpec.describe ShortenNamesOfEuropeanStocks do
  it "takes the legal form out of the names of European stocks, and leaves the others alone" do
    names = { "MC.PA" => "LVMH Moët Hennessy Louis Vuitton SE", "OR.PA" => "L'Oréal S.A.", "AAPL" => "Mine" }
    names.each { |symbol, name| create(:stock, symbol: symbol, name: name) }

    ActiveRecord::Migration.suppress_messages { described_class.new.up }

    expect(Asset.order(:symbol).pluck(:symbol, :name)).to eq([%w[AAPL Mine], %w[MC.PA LVMH], %w[OR.PA L'Oréal]])
  end
end
