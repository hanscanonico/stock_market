# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The sync button of one instrument" do
  before { sign_in create(:user, :admin) }

  it "marks the row as syncing and says so in a toast", :aggregate_failures do
    post sync_single_admin_instruments_path, params: { symbol: "AAPL", name: "Apple Inc.", category: "stock" },
                                             as: :turbo_stream

    row, toast = response.parsed_body.css("turbo-stream").to_a
    expect(row["target"]).to eq("asset_row_AAPL_actions")
    expect(row.at_css(".spinner")).to be_present
    expect(toast["target"]).to eq("toast_container")
    expect(toast.text).to include("Syncing AAPL...")
  end
end
