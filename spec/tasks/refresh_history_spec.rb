# frozen_string_literal: true

require "rails_helper"

RSpec.describe "data:refresh_history rake task" do
  subject(:invoke) { Rake::Task["data:refresh_history"].invoke }

  before { Rake::Task["data:refresh_history"].reenable }

  around do |example|
    category = ENV.delete("CATEGORY")
    example.run
  ensure
    ENV["CATEGORY"] = category
  end

  it "queues a full-history refresh of every asset as an admin run" do
    expect { invoke }.to output(/every category/).to_stdout

    expect(DailyAssetUpdateJob).to have_been_enqueued.with(category: nil, source: "admin", full_history: true)
  end

  it "limits the refresh to the category it is given" do
    ENV["CATEGORY"] = "crypto"

    expect { invoke }.to output(/crypto/).to_stdout

    expect(DailyAssetUpdateJob).to have_been_enqueued.with(category: "crypto", source: "admin", full_history: true)
  end
end
