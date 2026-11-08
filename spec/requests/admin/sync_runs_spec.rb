# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin sync runs", type: :request do
  before { sign_in create(:user, role: "admin") }

  it "names a run for a category that no longer exists instead of showing a missing translation" do
    create(:asset_sync_run, :completed, category: "bond")

    get admin_sync_runs_path

    expect(response.body).to include("Bond")
    expect(response.body).not_to include("translation missing")
  end
end
