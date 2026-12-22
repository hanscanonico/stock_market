# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin asset edit", :js do
  let(:admin) { create(:user, role: "admin") }
  let(:stock) { create(:stock, custom_name: "Original Name") }

  before do
    login_as(admin, scope: :user)
    accept_cookie_consent
    visit edit_admin_instrument_path(stock)
    fill_in I18n.t("admin.assets.edit.custom_name_label"), with: "Typed Name"
  end

  it "discards the typed custom name on Cancel and returns to the list" do
    click_on I18n.t("admin.assets.edit.cancel_button")

    expect(page).to have_css("h1", text: I18n.t("admin.assets.index.heading"))
    expect(page).to have_current_path(admin_instruments_path)
    expect(page).to have_no_css(".alert-success")
    expect(stock.reload.custom_name).to eq("Original Name")
  end

  it "saves the typed custom name on Update" do
    click_on I18n.t("admin.assets.edit.update_button")

    expect(page).to have_css(".alert-success", text: I18n.t("flash.admin.asset_updated"))
    expect(page).to have_current_path(admin_instruments_path)
    expect(stock.reload.custom_name).to eq("Typed Name")
  end
end
