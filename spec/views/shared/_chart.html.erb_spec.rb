# frozen_string_literal: true

require "rails_helper"

RSpec.describe "shared/_chart" do
  let(:chart_data) { { labels: [], datasets: [] } }
  let(:chart_options) { {} }

  it "renders without extra_controls" do
    render partial: "shared/chart",
           locals: { chart_data: chart_data, chart_options: chart_options }

    expect(rendered).to have_css(".chart-container")
    expect(rendered).to have_css("[data-controller='stock-chart']")
  end

  it "inlines the given series with no loading status", :aggregate_failures do
    render partial: "shared/chart", locals: { chart_data: chart_data, chart_options: chart_options }

    expect(rendered).to have_css("[data-stock-chart-data-value='#{chart_data.to_json}']")
    expect(rendered).to have_no_css("[data-stock-chart-target='status']")
    expect(rendered).to have_no_css("[data-stock-chart-loading-message-value]")
    expect(rendered).to have_no_text(t("shared.chart.loading"))
  end

  context "with a chart_url" do
    before do
      render partial: "shared/chart", locals: { chart_url: "/instruments/AAPL/chart", chart_options: chart_options }
    end

    it "points the controller at the url instead of inlining a series", :aggregate_failures do
      expect(rendered).to have_css("[data-stock-chart-url-value='/instruments/AAPL/chart']")
      expect(rendered).to have_no_css("[data-stock-chart-data-value]")
    end

    it "renders a loading status" do
      expect(rendered).to have_css("[role='status'][data-stock-chart-target='status']", text: t("shared.chart.loading"))
    end
  end

  it "draws no indicator pane on a page that gives none" do
    render partial: "shared/chart", locals: { chart_data: chart_data, chart_options: chart_options }

    expect(rendered).to have_no_css(".indicator-pane", visible: :all)
  end
end
