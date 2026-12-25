# frozen_string_literal: true

require "rails_helper"

RSpec.describe "shared/_chart" do
  let(:chart_data) { { labels: [], datasets: [] } }

  def render_chart(**)
    render partial: "shared/chart", locals: { chart_options: {}, chart_label: "AAPL Price Chart", ** }
  end

  it "renders without extra_controls" do
    render_chart(chart_data: chart_data)

    expect(rendered).to have_css(".chart-container")
    expect(rendered).to have_css("[data-controller='stock-chart']")
  end

  it "names the drawing for a visitor who can't see it" do
    render_chart(chart_data: chart_data)

    expect(rendered).to have_css("canvas[role='img'][aria-label='AAPL Price Chart']")
  end

  it "says how to zoom under a chart that does", :aggregate_failures do
    render_chart(chart_data: chart_data)
    expect(rendered).to have_no_css(".chart-zoom")

    render_chart(chart_data: chart_data, chart_options: { plugins: { zoom: {} } })
    expect(rendered).to have_css(".chart-body + .chart-zoom button", visible: :all, text: "Reset zoom")
  end

  it "inlines the given series with no loading status", :aggregate_failures do
    render_chart(chart_data: chart_data)

    expect(rendered).to have_css("[data-stock-chart-data-value='#{chart_data.to_json}']")
    expect(rendered).to have_no_css("[data-stock-chart-target='status']")
    expect(rendered).to have_no_css("[data-stock-chart-loading-message-value]")
    expect(rendered).to have_no_text(t("shared.chart.loading"))
  end

  context "with a chart_url" do
    before { render_chart(chart_url: "/instruments/AAPL/chart") }

    it "points the controller at the url instead of inlining a series", :aggregate_failures do
      expect(rendered).to have_css("[data-stock-chart-url-value='/instruments/AAPL/chart']")
      expect(rendered).to have_no_css("[data-stock-chart-data-value]")
    end

    it "renders a loading status" do
      expect(rendered).to have_css("[role='status'][data-stock-chart-target='status']", text: t("shared.chart.loading"))
    end
  end
end
