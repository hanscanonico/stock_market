# frozen_string_literal: true

require "rails_helper"

RSpec.describe "shared/_chart", type: :view do
  let(:chart_data) { { labels: [], datasets: [] } }
  let(:chart_options) { {} }

  it "renders without extra_controls" do
    render partial: "shared/chart",
           locals: { chart_data: chart_data, chart_options: chart_options }

    expect(rendered).to have_css(".chart-container")
    expect(rendered).to have_css("[data-controller='stock-chart']")
  end

  it "renders paned indicator panes with hidden attribute" do
    render partial: "shared/chart",
           locals: { chart_data: chart_data, chart_options: chart_options }

    IndicatorConfig::REGISTRY.values.select(&:paned?).each do |config|
      klass = "#{config.kind.to_s.dasherize}-pane"
      expect(rendered).to include("class=\"indicator-pane #{klass}\" hidden")
    end
  end

  context "with pane_chrome: false" do
    it "does not render pane chrome" do
      render partial: "shared/chart",
             locals: { chart_data: chart_data, chart_options: chart_options, pane_chrome: false }

      expect(rendered).not_to have_css(".pane-chrome")
    end
  end
end
