# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Analytics library" do
  it "is not downloaded ahead of the visitor's consent", :aggregate_failures do
    get root_path

    page = Capybara.string(response.body)
    expect(page).to have_css("link[rel=modulepreload]", visible: :all)
    expect(page).to have_no_css("link[rel=modulepreload][href*=posthog]", visible: :all)
  end
end
