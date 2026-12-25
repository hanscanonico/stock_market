# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Moving average overlay indicators (WMA, HMA, DEMA, TEMA)" do
  before do
    driven_by(:rack_test)
    seed_asset_values(stock, (1..30).map { |n| n.days.ago.to_date }) do |_date, index|
      n = index + 1
      { close: 150.0 + n, open: 149.0 + n, high: 151.0 + n, low: 148.0 + n }
    end
  end

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  %i[wma hma dema tema].each do |kind|
    describe kind.upcase.to_s do
      let(:indicator_path) { indicator_instrument_path(symbol: stock.symbol, kind: kind) }
      let(:default_periods) { [20, 50, 100, 200] }

      context "as a guest" do
        it "shows all period checkboxes" do
          visit indicator_path

          default_periods.each do |period|
            expect(page).to have_field("#{kind}_periods[]", with: period.to_s)
          end
        end
      end

      context "as a free user" do
        let(:free_user) { create(:user, confirmed_at: Time.current) }

        before { login_as(free_user, scope: :user) }

        it "shows all period checkboxes" do
          visit indicator_path

          default_periods.each do |period|
            expect(page).to have_field("#{kind}_periods[]", with: period.to_s)
          end
        end
      end

      context "as a pro user" do
        let(:pro_user) { create(:user, :pro, confirmed_at: Time.current) }

        before { login_as(pro_user, scope: :user) }

        it "shows all four period checkboxes" do
          visit indicator_path

          default_periods.each do |period|
            expect(page).to have_field("#{kind}_periods[]", with: period.to_s)
          end
        end

        context "with a period selected" do
          it "renders the indicator controls panel" do
            visit indicator_instrument_path(:symbol => stock.symbol, :kind => kind,
                                            "#{kind}_periods" => [50])

            expect(page).to have_css("#indicator_#{kind}_settings .indicator-chip", count: 4)
          end
        end
      end
    end
  end
end
