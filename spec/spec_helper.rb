# frozen_string_literal: true

unless ENV["COVERAGE"] == "false"
  require "simplecov"
  require_relative "support/simplecov_profile"

  SimpleCov.start "rails" do
    instance_eval(&SIMPLECOV_PROFILE)

    # Partial and sharded (PARALLEL_TEST_GROUPS) runs cover a slice and would always trip the floor; the CI
    # `coverage` job enforces it once over collated shards. Ratchet: a few points below baseline (~93/~82).
    minimum_coverage line: 90, branch: 78 if ENV["CI"] && !ENV["PARALLEL_TEST_GROUPS"]
  end
end

RSpec.configure do |config|
  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.shared_context_metadata_behavior = :apply_to_host_groups

  config.order = :random
  Kernel.srand config.seed
end
