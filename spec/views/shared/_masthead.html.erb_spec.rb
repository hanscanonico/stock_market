# frozen_string_literal: true

require "rails_helper"

RSpec.describe "shared/_masthead", type: :view do
  include ActiveSupport::Testing::TimeHelpers

  around { |example| travel_to(Date.new(2026, 11, 21)) { example.run } }

  it "shows the date and the wordmark" do
    render partial: "shared/masthead"

    expect(rendered).to have_css(".masthead", text: "21 NOV 2026")
    expect(rendered).to have_css(".masthead-wordmark", text: "VantageLedger")
  end

  it "claims no volume or issue number" do
    render partial: "shared/masthead"

    expect(rendered).to have_no_text(/Vol\.|No\./)
  end

  it "shows the market label it is given" do
    render partial: "shared/masthead", locals: { market: "NASDAQ OPEN" }

    expect(rendered).to have_css(".masthead-meta-right", text: "NASDAQ OPEN")
  end
end
