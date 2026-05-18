# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Moving average overlay indicators (WMA, HMA, DEMA, TEMA)", type: :system do
  before { driven_by(:rack_test) }

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }

  before do
    (1..30).each do |n|
      create(:stock_value, asset: stock, date: n.days.ago.to_date,
                           close: 150.0 + n, open: 149.0 + n, high: 151.0 + n, low: 148.0 + n)
    end
  end

  %i[wma hma dema tema].each do |kind|
    describe kind.upcase.to_s do
      let(:indicator_path) { indicator_instrument_path(symbol: stock.symbol, kind: kind) }

      context "as a guest" do
        it "shows the sign-up teaser" do
          visit indicator_path

          expect(page).to have_text(I18n.t("gates.#{kind}_teaser"))
        end

        it "does not show period checkboxes" do
          visit indicator_path

          expect(page).not_to have_field("#{kind}_periods[]")
        end
      end

      context "as a free user" do
        let(:free_user) { create(:user, confirmed_at: Time.current) }

        before { login_as(free_user, scope: :user) }

        it "shows only the free period (50)" do
          visit indicator_path

          expect(page).to have_field("#{kind}_periods[]", with: "50")
          [20, 100, 200].each do |p|
            expect(page).not_to have_field("#{kind}_periods[]", with: p.to_s)
          end
        end

        it "shows an upgrade prompt" do
          visit indicator_path

          expect(page).to have_text(I18n.t("gates.#{kind}_upgrade"))
          expect(page).to have_link(I18n.t("gates.upgrade_link"))
        end
      end

      context "as a pro user" do
        let(:pro_user) { create(:user, :pro, confirmed_at: Time.current) }

        before { login_as(pro_user, scope: :user) }

        it "shows all four period checkboxes" do
          visit indicator_path

          [20, 50, 100, 200].each do |period|
            expect(page).to have_field("#{kind}_periods[]", with: period.to_s)
          end
        end

        it "does not show the upgrade prompt" do
          visit indicator_path

          expect(page).not_to have_text(I18n.t("gates.#{kind}_upgrade"))
        end

        context "with a period selected" do
          it "renders the indicator controls panel" do
            visit indicator_instrument_path(:symbol => stock.symbol, :kind => kind,
                                            "#{kind}_periods" => [50])

            expect(page).to have_css(".#{kind}-controls")
          end
        end
      end
    end
  end
end
