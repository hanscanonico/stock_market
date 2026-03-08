# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Plan-gated simulation features", type: :system do
  before { driven_by(:rack_test) }

  let!(:stock) { create(:stock, symbol: "AAPL", name: "Apple Inc.", currency: "USD") }
  let!(:comparison_stock) { create(:stock, symbol: "MSFT", name: "Microsoft Corp.", currency: "USD") }

  context "as a guest" do
    it "replaces the comparison selector with a sign-up prompt" do
      visit investment_simulations_path

      expect(page).not_to have_select(:comparison_asset_symbol)
      expect(page).to have_text(I18n.t("gates.compare_simulation"))
      expect(page).to have_link(I18n.t("gates.signup_link"), href: new_user_registration_path)
    end

    it "caps history quick-select buttons to 1Y" do
      visit investment_simulations_path

      expect(page).to have_button("1Y")
      expect(page).not_to have_button("2Y")
      expect(page).not_to have_button("5Y")
    end
  end

  context "as a free user" do
    let(:free_user) { create(:user, confirmed_at: Time.current) }

    before { login_as(free_user, scope: :user) }

    it "replaces the comparison selector with an upgrade prompt" do
      visit investment_simulations_path

      expect(page).not_to have_select(:comparison_asset_symbol)
      expect(page).to have_text(I18n.t("gates.compare_simulation"))
      expect(page).to have_link(I18n.t("gates.upgrade_link"))
    end

    it "shows full history quick-select buttons" do
      visit investment_simulations_path

      expect(page).to have_button("2Y")
      expect(page).to have_button("5Y")
    end
  end

  context "as a pro user" do
    let(:pro_user) { create(:user, :pro, confirmed_at: Time.current) }

    before { login_as(pro_user, scope: :user) }

    it "shows the comparison asset selector" do
      visit investment_simulations_path

      expect(page).to have_select(:comparison_asset_symbol)
    end

    it "shows the comparison selector with available assets" do
      visit investment_simulations_path

      expect(page).to have_select(:comparison_asset_symbol,
                                  with_options: [I18n.t("investment_simulations.form.none")])
    end
  end
end
