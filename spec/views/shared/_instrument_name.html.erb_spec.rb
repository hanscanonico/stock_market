# frozen_string_literal: true

require "rails_helper"

RSpec.describe "shared/_instrument_name" do
  def render_name(**)
    render partial: "shared/instrument_name", locals: { name: "NVDA", detail: "NVIDIA Corporation", href: "/instruments/NVDA", ** }
  end

  it "heads its row with one link, which both lines name" do
    render_name

    expect(rendered).to have_css("th[scope=row] > a[href='/instruments/NVDA'][data-turbo-frame=_top]",
                                 text: "NVDA NVIDIA Corporation", normalize_ws: true)
  end

  it "keeps both lines for an instrument that has no page", :aggregate_failures do
    render_name(href: nil)

    expect(rendered).to have_css("th[scope=row]", text: "NVDA NVIDIA Corporation", normalize_ws: true)
    expect(rendered).to have_no_css("a")
  end
end
