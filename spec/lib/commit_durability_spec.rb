# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Commits in production" do
  it "wait for the disk in every database but the cache" do
    settings = ActiveRecord::Base.configurations.configs_for(env_name: "production").to_h do |database|
      [database.name, database.configuration_hash.dig(:variables, "synchronous_commit")]
    end

    expect(settings).to eq("primary" => nil, "cache" => "off", "queue" => nil, "cable" => nil)
  end
end
