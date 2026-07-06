# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetsController, type: :controller do
  describe "GET #indicator caching" do
    let(:pro_user) { create(:user, :pro) }
    let(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.") }
    let!(:stock_values) do
      seed_asset_values(stock, (1..200).map { |i| i.days.ago.to_date }) do |_date, index|
        { close: 100.0 + index + 1 }
      end
    end

    # Test env uses a :null_store; swap in a real store so the cache engages.
    let(:memory_cache) { ActiveSupport::Cache::MemoryStore.new }

    before do
      allow(Rails).to receive(:cache).and_return(memory_cache)
      sign_in pro_user
      stock.update!(last_synced_at: Time.current)
      allow(Indicators::SmaDataBuilderService).to receive(:call).and_call_original
    end

    def request_sma
      get :indicator, params: { symbol: stock.symbol, kind: "sma", sma_periods: [20] }
    end

    it "computes the indicator once across identical requests and replays the datasets" do
      request_sma
      first = assigns(:indicator)[:datasets]
      request_sma

      expect(Indicators::SmaDataBuilderService).to have_received(:call).once
      expect(assigns(:indicator)[:datasets]).to eq(first)
    end

    it "recomputes after the asset is re-synced" do
      request_sma
      stock.update!(last_synced_at: 1.hour.from_now)
      request_sma

      expect(Indicators::SmaDataBuilderService).to have_received(:call).twice
    end

    context "when the asset has never been synced" do
      before { stock.update!(last_synced_at: nil) }

      it "bypasses the cache and recomputes every request" do
        request_sma
        request_sma

        expect(Indicators::SmaDataBuilderService).to have_received(:call).twice
      end
    end
  end
end
