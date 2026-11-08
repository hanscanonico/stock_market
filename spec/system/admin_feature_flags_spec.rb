# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin feature flags", type: :system do
  before do
    driven_by(:rack_test)
    Flipper.add(:example_flag)
    login_as(create(:user, role: "admin"), scope: :user)
  end

  it "rolls a feature out to a percentage of actors from the admin panel" do
    visit admin_sync_runs_path
    click_link I18n.t("admin.shared.tabs.feature_flags")
    click_link "example_flag"

    within("form[action$='/example_flag/percentage_of_actors']:has(input[type=number])") do
      find("input[type=number]").set(20)
      click_button "Save"
    end

    expect(page).to have_text("Enabled for 20% of actors")
    expect(Flipper[:example_flag].percentage_of_actors_value).to eq(20)
  end
end
