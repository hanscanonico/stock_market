# frozen_string_literal: true

require "rails_helper"

RSpec.describe Articles::YearlyPurchasesService do
  subject(:result) { described_class.call(symbol: "^FCHI") }

  let(:index) { create(:index, symbol: "^FCHI") }

  # The first and the last day of every month close at 100, but for the closes given by date.
  def seed(from, to, closes = {})
    dates = (from..to).select { |date| date.day == 1 || date == date.end_of_month }
    seed_asset_values(index, dates) { |date, _i| { close: closes.fetch(date.to_s, 100) } }
  end

  context "with two full years and the start of a third" do
    before do
      seed(Date.new(2022, 1, 1), Date.new(2024, 2, 1),
           "2022-01-01" => 80, "2022-05-31" => 50, "2022-06-01" => 60, "2023-09-30" => 200, "2023-12-31" => 120, "2024-02-01" => 10)
    end

    it "values each way of buying at the close of the last full year", :aggregate_failures do
      expect(result).to have_attributes(first_year: 2022, last_year: 2023, paid: 2_400)
      expect(result.values.keys).to eq(%i[lowest first monthly highest])
      expect(result.values[:lowest]).to be_within(0.001).of(120 * ((1_200 / 50.0) + (1_200 / 100.0)))
      expect(result.values[:first]).to be_within(0.001).of(120 * ((1_200 / 80.0) + (1_200 / 100.0)))
      expect(result.values[:monthly]).to be_within(0.001).of(120 * ((100 / 80.0) + (100 / 60.0) + 10 + 12))
      expect(result.values[:highest]).to be_within(0.001).of(120 * ((1_200 / 100.0) + (1_200 / 200.0)))
    end
  end

  it "leaves out a first year that had begun before the history" do
    seed(Date.new(2021, 3, 1), Date.new(2024, 2, 1))

    expect(result).to have_attributes(first_year: 2022, last_year: 2023)
  end

  it "starts again after a hole in the history" do
    seed(Date.new(2021, 1, 1), Date.new(2024, 2, 1))
    index.asset_values.where(date: Date.new(2022, 3, 1)..Date.new(2022, 5, 31)).delete_all

    expect(result).to have_attributes(first_year: 2023, last_year: 2023)
  end

  { "its last days" => Date.new(2022, 12, 5)..Date.new(2022, 12, 31),
    "its first days" => Date.new(2022, 1, 1)..Date.new(2022, 1, 15),
    "a whole month" => Date.new(2022, 2, 1)..Date.new(2022, 2, 28) }.each do |part, dates|
    it "pays in only the years after one that lacks #{part}", :aggregate_failures do
      seed_asset_values(index, Date.new(2020, 1, 1)..Date.new(2024, 1, 2)) { |_date, _i| { close: 100 } }
      index.asset_values.where(date: dates).delete_all

      expect(result).to have_attributes(first_year: 2023, last_year: 2023, paid: 1_200)
      expect(result.values.values).to all(be_within(0.001).of(1_200))
    end
  end

  it "counts a year as full from its last session on", :aggregate_failures do
    seed(Date.new(2022, 1, 1), Date.new(2023, 12, 28))
    expect(result).to have_attributes(first_year: 2022, last_year: 2022)

    seed_asset_values(index, [Date.new(2023, 12, 29)]) { { close: 100 } }
    expect(described_class.call(symbol: "^FCHI")).to have_attributes(first_year: 2022, last_year: 2023)
  end

  it "has nothing to show without the index, its prices or a full year", :aggregate_failures do
    expect(described_class.call(symbol: "^FCHI")).to be_nil
    index
    expect(described_class.call(symbol: "^FCHI")).to be_nil
    seed(Date.new(2023, 3, 1), Date.new(2024, 2, 1))
    expect(described_class.call(symbol: "^FCHI")).to be_nil
  end
end
