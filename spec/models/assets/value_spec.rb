# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::Value do
  describe "associations" do
    it { is_expected.to belong_to(:asset) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:date) }
    it { is_expected.to validate_presence_of(:open) }
    it { is_expected.to validate_presence_of(:high) }
    it { is_expected.to validate_presence_of(:low) }
    it { is_expected.to validate_presence_of(:close) }
    it { is_expected.to validate_presence_of(:volume) }

    it "validates uniqueness of date scoped to stock_id" do
      stock = create(:stock)
      create(:stock_value, asset: stock, date: Date.current)
      duplicate_value = build(:stock_value, asset: stock, date: Date.current)
      expect(duplicate_value).not_to be_valid
      expect(duplicate_value.errors[:date]).to include("has already been taken")
    end

    it "validates numericality of price fields" do
      stock_value = build(:stock_value, open: -1)
      expect(stock_value).not_to be_valid
      expect(stock_value.errors[:open]).to include("must be greater than or equal to 0")
    end

    it "validates numericality of volume" do
      stock_value = build(:stock_value, volume: -1)
      expect(stock_value).not_to be_valid
      expect(stock_value.errors[:volume]).to include("must be greater than or equal to 0")
    end

    describe "business rule validations" do
      # Use AssetValue.new directly to bypass factory callbacks that auto-correct values
      it "validates high is greater than or equal to low" do
        stock_value = described_class.new(asset: create(:stock), date: 1.day.ago, high: 100.0, low: 110.0, open: 105.0, close: 105.0, volume: 1000)
        expect(stock_value).not_to be_valid
        expect(stock_value.errors[:high]).to include("must be greater than or equal to 110.0")
      end

      it "validates date is not in the future" do
        stock_value = build(:stock_value, date: 1.day.from_now)
        expect(stock_value).not_to be_valid
        expect(stock_value.errors[:date]).to include("cannot be in the future")
      end

      it "allows valid OHLC values" do
        stock_value = build(:stock_value, high: 110.0, low: 95.0, open: 100.0, close: 105.0)
        expect(stock_value).to be_valid
      end
    end
  end

  describe "scopes" do
    let(:stock) { create(:stock) }
    let!(:old_value) { create(:stock_value, asset: stock, date: 1.week.ago) }
    let!(:new_value) { create(:stock_value, asset: stock, date: 1.day.ago) }

    describe ".recent" do
      it "orders by date descending" do
        expect(stock.asset_values.recent).to eq([new_value, old_value])
      end
    end

    describe ".chronological" do
      it "orders by date ascending" do
        expect(stock.asset_values.chronological).to eq([old_value, new_value])
      end
    end

    describe ".on_or_before" do
      it "returns values dated on or before the given date" do
        result = stock.asset_values.on_or_before(2.days.ago.to_date)
        expect(result).to include(old_value)
        expect(result).not_to include(new_value)
      end
    end

    describe ".before" do
      it "returns only values strictly before the given date" do
        result = stock.asset_values.before(new_value.date)
        expect(result).to include(old_value)
        expect(result).not_to include(new_value)
      end
    end

    describe ".trailing_by_asset" do
      let(:other) { create(:stock) }
      let!(:middle_value) { create(:stock_value, asset: stock, date: 3.days.ago) }
      let!(:other_value) { create(:stock_value, asset: other, date: 1.day.ago) }

      it "returns each asset's last count rows, oldest first" do
        result = described_class.trailing_by_asset([stock.id, other.id], 2)

        expect(result.transform_values { |rows| rows.map(&:id) })
          .to eq(stock.id => [middle_value.id, new_value.id], other.id => [other_value.id])
      end

      it "leaves out rows dated after as_of" do
        result = described_class.trailing_by_asset([stock.id], 2, as_of: middle_value.date)

        expect(result[stock.id].map(&:id)).to eq([old_value.id, middle_value.id])
      end

      it "reads each figure as the record does, down to its type" do
        middle_value.update!(open: 10.1, high: 12.34, low: 9.87, close: 11.0, volume: 123)

        bar = described_class.trailing_by_asset([stock.id], 1, as_of: middle_value.date)[stock.id].first

        expect(bar.to_h.values).to match(middle_value.reload.slice(*bar.members).values.map { |figure| eql(figure) })
      end
    end

    describe ".by_date_range" do
      let(:test_stock) { create(:stock) }
      let!(:value1) { create(:stock_value, asset: test_stock, date: 5.days.ago) }
      let!(:value2) { create(:stock_value, asset: test_stock, date: 4.days.ago) }
      let!(:value3) { create(:stock_value, asset: test_stock, date: 3.days.ago) }
      let!(:value4) { create(:stock_value, asset: test_stock, date: 2.days.ago) }
      let!(:value5) { create(:stock_value, asset: test_stock, date: 1.day.ago) }

      it "returns values within the specified date range ordered by date ascending" do
        start_date = 4.days.ago
        end_date = 2.days.ago
        result = test_stock.asset_values.by_date_range(start_date, end_date).to_a

        expect(result).to include(value2, value3, value4)
        expect(result).not_to include(value1, value5)
        expect(result).to eq([value2, value3, value4])
      end

      it "orders results by date ascending" do
        start_date = 5.days.ago
        end_date = 2.days.ago
        result = test_stock.asset_values.by_date_range(start_date, end_date).to_a

        expect(result.map(&:date)).to eq([value1.date, value2.date, value3.date, value4.date])
      end

      context "when both dates are nil" do
        it "returns all values ordered by date ascending" do
          result = test_stock.asset_values.by_date_range(nil, nil).to_a

          expect(result).to include(value1, value2, value3, value4, value5)
          expect(result.map(&:date)).to eq([value1.date, value2.date, value3.date, value4.date, value5.date])
        end
      end

      context "when start_date is nil" do
        it "returns all values up to end_date ordered by date ascending" do
          end_date = 3.days.ago
          result = test_stock.asset_values.by_date_range(nil, end_date).to_a

          expect(result).to include(value1, value2, value3)
          expect(result).not_to include(value4, value5)
          expect(result.map(&:date)).to eq([value1.date, value2.date, value3.date])
        end
      end

      context "when end_date is nil" do
        it "returns all values from start_date onwards ordered by date ascending" do
          start_date = 4.days.ago
          result = test_stock.asset_values.by_date_range(start_date, nil).to_a

          expect(result).to include(value2, value3, value4, value5)
          expect(result).not_to include(value1)
          expect(result.map(&:date)).to eq([value2.date, value3.date, value4.date, value5.date])
        end
      end

      context "with multiple stocks" do
        let(:other_stock) { create(:stock) }
        let!(:other_value) { create(:stock_value, asset: other_stock, date: 4.days.ago) }

        it "only returns values for the specified stock" do
          start_date = 5.days.ago
          end_date = 2.days.ago
          result = test_stock.asset_values.by_date_range(start_date, end_date).to_a

          expect(result).not_to include(other_value)
        end
      end
    end
  end

  describe ".price_stats" do
    let(:stock) { create(:stock) }

    context "with sufficient values" do
      let!(:first_value) { create(:stock_value, asset: stock, date: 2.days.ago, close: 100.0) }
      let!(:last_value)  { create(:stock_value, asset: stock, date: 1.day.ago, close: 110.0) }

      it "returns correct stats hash" do
        result = described_class.price_stats(stock.asset_values.order(:date))
        expect(result).to eq(first_price: 100.0, last_price: 110.0, price_change: 10.0, percent_change: 10.0,
                             points: 10.0)
      end
    end

    context "with negative price change" do
      let!(:first_value) { create(:stock_value, asset: stock, date: 2.days.ago, close: 100.0) }
      let!(:last_value)  { create(:stock_value, asset: stock, date: 1.day.ago, close: 90.0) }

      it "returns negative change values" do
        result = described_class.price_stats(stock.asset_values.order(:date))
        expect(result[:price_change]).to eq(-10.0)
        expect(result[:percent_change]).to eq(-10.0)
      end
    end

    context "with zero first price" do
      let!(:first_value) { create(:stock_value, asset: stock, date: 2.days.ago, open: 0.0, high: 5.0, low: 0.0, close: 0.0) }
      let!(:last_value)  { create(:stock_value, asset: stock, date: 1.day.ago, close: 100.0) }

      it "returns zero percent_change to avoid division by zero" do
        result = described_class.price_stats(stock.asset_values.order(:date))
        expect(result[:percent_change]).to eq(0)
      end
    end

    context "with only one value" do
      let!(:single_value) { create(:stock_value, asset: stock, date: 1.day.ago, close: 100.0) }

      it "returns nil" do
        expect(described_class.price_stats(stock.asset_values)).to be_nil
      end
    end

    context "with empty array" do
      it "returns nil" do
        expect(described_class.price_stats([])).to be_nil
      end
    end

    context "with ConvertedValue structs (duck-typed)" do
      let(:converted_value_class) { Currencies::ConverterService::ConvertedValue }
      let(:values) do
        [
          converted_value_class.new(date: 2.days.ago, open: 100.0, high: 110.0, low: 95.0, close: 100.0, volume: 1000),
          converted_value_class.new(date: 1.day.ago,  open: 100.0, high: 115.0, low: 98.0, close: 120.0, volume: 1000)
        ]
      end

      it "returns correct stats for duck-typed values" do
        result = described_class.price_stats(values)
        expect(result).to eq(first_price: 100.0, last_price: 120.0, price_change: 20.0, percent_change: 20.0,
                             points: 20.0)
      end
    end
  end

  describe "#change_percent_since" do
    let(:stock_value) { build(:stock_value, open: 110.0, close: 105.0) }

    it "compares the close with the previous close, not with the day's open" do
      expect(stock_value.change_percent_since(build(:stock_value, close: 100.0))).to eq(5.0)
    end

    it "is nil without a previous bar" do
      expect(stock_value.change_percent_since(nil)).to be_nil
    end

    it "is nil after a close of zero" do
      expect(stock_value.change_percent_since(build(:stock_value, close: 0))).to be_nil
    end
  end
end
