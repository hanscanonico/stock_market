# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assets::ShowPage do
  let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let!(:value1) { create(:stock_value, asset: stock, date: 3.days.ago, close: 150.0) }
  let!(:value2) { create(:stock_value, asset: stock, date: 2.days.ago, close: 151.0) }
  let!(:value3) { create(:stock_value, asset: stock, date: 1.day.ago,  close: 152.0) }

  let(:guest_ability)   { Ability.new(nil) }
  let(:free_user)       { create(:user) }
  let(:free_ability)    { Ability.new(free_user) }
  let(:pro_user)        { create(:user, :pro) }
  let(:pro_ability)     { Ability.new(pro_user) }

  def build(ability: free_ability, **params)
    described_class.build(
      params: ActionController::Parameters.new({ symbol: stock.symbol }.merge(params)).permit!,
      ability: ability
    )
  end

  describe "presenter attributes" do
    it "returns an Assets::ShowPage instance" do
      expect(build).to be_a(Assets::ShowPage)
    end

    it "exposes asset" do
      expect(build.asset).to eq(stock)
    end

    it "exposes asset_values" do
      expect(build.asset_values).to contain_exactly(value1, value2, value3)
    end

    it "exposes data_points_count" do
      expect(build.data_points_count).to eq(3)
    end

    it "exposes data_points_count without issuing a count query" do
      presenter = build
      counts = []
      subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
        counts << payload[:sql] if payload[:sql].match?(/SELECT COUNT\(\*\) FROM "asset_values"/)
      end
      begin
        presenter.data_points_count
      ensure
        ActiveSupport::Notifications.unsubscribe(subscriber)
      end
      expect(counts).to be_empty
    end

    it "offers no comparison choices without an active comparison" do
      create(:stock, symbol: "MSFT")

      expect(build.comparison_choices).to be_empty
    end

    it "offers only the active comparison as a choice" do
      other = create(:stock, symbol: "MSFT")

      expect(build(compare_with: other.symbol).comparison_choices).to eq([other])
    end

    context "with multiple values" do
      it "exposes price_stats" do
        presenter = build
        expect(presenter.price_stats).to be_present
        expect(presenter.price_stats[:first_price]).to eq(150.0)
        expect(presenter.price_stats[:last_price]).to eq(152.0)
      end
    end

    context "with only one value" do
      it "exposes nil price_stats" do
        single = create(:stock)
        create(:stock_value, asset: single, date: Date.current, close: 99.0)
        presenter = described_class.build(
          params: ActionController::Parameters.new(symbol: single.symbol).permit!,
          ability: free_ability
        )
        expect(presenter.price_stats).to be_nil
      end
    end

    it "exposes returns_strip as an array" do
      expect(build.returns_strip).to be_an(Array)
    end

    it "exposes chart_data with one dataset" do
      expect(build.chart_data[:datasets].length).to eq(1)
    end

    it "exposes chart_options with the stock title" do
      title = build.chart_options[:plugins][:title][:text]
      expect(title).to eq("AAPL Price Chart")
    end
  end

  describe "date filtering" do
    it "filters asset_values by start_date and end_date" do
      presenter = build(start_date: 2.days.ago.to_date.to_s, end_date: Date.current.to_s)
      expect(presenter.asset_values).to contain_exactly(value2, value3)
    end

    it "exposes start_date and end_date" do
      presenter = build(start_date: "2025-01-01", end_date: "2025-12-31")
      expect(presenter.start_date).to eq(Date.parse("2025-01-01"))
      expect(presenter.end_date).to eq(Date.parse("2025-12-31"))
    end

    it "ignores invalid date strings" do
      presenter = build(start_date: "not-a-date")
      expect(presenter.start_date).to be_nil
    end
  end

  describe "gate_history" do
    context "as a guest (can view full history)" do
      it "does not gate the start_date" do
        expect(build(start_date: 5.years.ago.to_date.to_s, ability: guest_ability).start_date).to eq(5.years.ago.to_date)
      end

      it "does not set history_limited" do
        expect(build(ability: guest_ability).history_limited).to be_nil
      end
    end

    context "as a free user (can view full history)" do
      it "does not gate the start_date" do
        expect(build(start_date: 5.years.ago.to_date.to_s, ability: free_ability).start_date).to eq(5.years.ago.to_date)
      end

      it "does not set history_limited" do
        expect(build(ability: free_ability).history_limited).to be_nil
      end
    end
  end

  describe "gate_comparison" do
    let(:other) { create(:stock, symbol: "MSFT") }

    before do
      create(:stock_value, asset: other, date: 2.days.ago, close: 300.0)
      create(:stock_value, asset: other, date: 1.day.ago,  close: 301.0)
    end

    context "as a guest (can compare)" do
      it "loads the comparison asset" do
        expect(build(compare_with: other.symbol, ability: guest_ability).comparison_asset).to eq(other)
      end
    end

    context "as a free user (can compare)" do
      it "loads the comparison asset" do
        expect(build(compare_with: other.symbol, ability: free_ability).comparison_asset).to eq(other)
      end

      it "loads comparison_asset_values" do
        expect(build(compare_with: other.symbol, ability: free_ability).comparison_asset_values.count).to eq(2)
      end

      it "includes comparison symbol in chart title" do
        title = build(compare_with: other.symbol, ability: free_ability).chart_options[:plugins][:title][:text]
        expect(title).to eq("AAPL Price Chart vs MSFT")
      end

      context "with an unknown compare_with symbol" do
        it "returns nil comparison_asset" do
          expect(build(compare_with: "UNKNOWN", ability: free_ability).comparison_asset).to be_nil
        end
      end
    end
  end

  describe "gate_currency" do
    let(:fx_pair) do
      create(:foreign_exchange, symbol: "EURUSD=X", base_currency: "EUR", quote_currency: "USD")
    end

    before do
      (1..3).each do |i|
        create(:stock_value, asset: fx_pair, date: i.days.ago.to_date,
                             close: 1.1, open: 1.09, high: 1.11, low: 1.08)
      end
    end

    context "as a free user (can select currency)" do
      it "uses the requested display_currency" do
        expect(build(display_currency: "EUR", ability: free_ability).display_currency).to eq("EUR")
      end

      it "populates available_currencies" do
        expect(build(ability: free_ability).available_currencies).to include("USD", "EUR")
      end
    end

    context "as a pro user (can select currency)" do
      it "uses the requested display_currency" do
        expect(build(display_currency: "EUR", ability: pro_ability).display_currency).to eq("EUR")
      end

      it "populates available_currencies" do
        expect(build(ability: pro_ability).available_currencies).to include("USD", "EUR")
      end
    end
  end

  describe "AI description" do
    context "without a description" do
      it "has no about text" do
        expect(build.about_text).to be_nil
        expect(build.about_paragraphs).to be_empty
      end

      it "falls back to the generic SEO description" do
        expect(build.seo_description)
          .to eq(I18n.t("seo.asset.description", name: "Apple Inc.", symbol: "AAPL"))
      end
    end

    context "with descriptions in several locales" do
      let(:english_body) { "#{'Apple designs consumer electronics and software. ' * 5}\n\nIts price follows demand." }

      before do
        create(:asset_description, asset: stock, locale: "en", body: english_body)
        create(:asset_description, asset: stock, locale: "fr", body: "Apple conçoit des appareils.")
      end

      it "exposes the description of the current locale" do
        expect(build.about_text).to eq(english_body)
        I18n.with_locale(:fr) { expect(build.about_text).to eq("Apple conçoit des appareils.") }
      end

      it "splits it into paragraphs on blank lines" do
        expect(build.about_paragraphs).to eq([english_body.split("\n\n").first.strip, "Its price follows demand."])
      end

      it "uses a word-boundary excerpt of it as the SEO description" do
        seo = build.seo_description

        expect(seo.length).to be <= described_class::SEO_DESCRIPTION_LENGTH
        expect(seo).to start_with("Apple designs consumer electronics")
        expect(seo).to end_with("...")
        expect(seo).not_to include("\n")
        expect(english_body.squish).to include(seo.delete_suffix("..."))
      end
    end
  end
end
