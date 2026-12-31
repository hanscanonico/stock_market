# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Introductions of pages" do
  # Dates, short notices, and pages with a look of their own.
  let(:others) do
    %w[arena/backtest_rounds/show articles/show assets/_home_hero devise/shared/_card errors/_page
       pages/privacy.en pages/privacy.fr subscriptions/new unsubscriptions/create unsubscriptions/show
       cross_emails/_expired cross_emails/_waiting cross_emails/confirmations/show cross_emails/renewals/show
       cross_emails/stops/create cross_emails/stops/show]
  end

  let(:after_titles) do
    views = Rails.root.join("app/views")
    views.glob("**/*.erb").to_h do |file|
      [file.relative_path_from(views).to_s.delete_suffix(".html.erb"), file.read[%r{</h1>\s*<p([^>]*)>}, 1]]
    end.compact
  end

  it "have one look", :aggregate_failures do
    expect(after_titles.size).to be > 60
    expect(after_titles.reject { |_view, attributes| attributes.include?("page-lead") }.keys).to match_array(others)
  end
end
