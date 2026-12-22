# frozen_string_literal: true

require "rubocop"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"
require "rubocop/rspec/shared_contexts"
require_relative "../../../../../lib/rubocop/cop/rails/job_enqueue_in_loop"

RSpec.describe RuboCop::Cop::Rails::JobEnqueueInLoop do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  include_context "config"

  it "flags a job queued for each item" do
    expect_offense(<<~RUBY)
      symbols.each do |symbol|
        SyncJob.perform_later(symbol)
                ^^^^^^^^^^^^^ Queue these jobs in one insert: build them with `new` and pass them to `ActiveJob.perform_all_later`.
      end
    RUBY
  end

  %w[
    each each_key each_pair each_value each_slice each_with_index each_with_object reverse_each
    find_each find_in_batches in_batches map flat_map filter_map times
  ].each do |loop_method|
    it "flags it inside #{loop_method}" do
      offenses = inspect_source("items.#{loop_method}(2) { |item| SyncJob.perform_later(item) }")

      expect(offenses.size).to eq(1)
    end
  end

  context "with the block parameter `it`" do
    include_context "ruby 3.4"

    it "flags it with options and under a condition" do
      expect_offense(<<~RUBY)
        Asset.find_each { SyncJob.set(wait: 5).perform_later(it) if it.synced? }
                                               ^^^^^^^^^^^^^ Queue these jobs in one insert: build them with `new` and pass them to `ActiveJob.perform_all_later`.
      RUBY
    end
  end

  it "flags it in a block inside the loop" do
    expect_offense(<<~RUBY)
      symbols.each_with_index do |symbol, i|
        I18n.with_locale(:en) { SyncJob.perform_later(symbol, i) }
                                        ^^^^^^^^^^^^^ Queue these jobs in one insert: build them with `new` and pass them to `ActiveJob.perform_all_later`.
      end
    RUBY
  end

  it "accepts one job, in a block that runs once or outside any" do
    expect_no_offenses(<<~RUBY)
      SyncJob.perform_later("AAPL")
      I18n.with_locale(:en) { SyncJob.perform_later("AAPL") }
      symbols.each { |symbol| log(symbol) } && SyncJob.perform_later
    RUBY
  end

  it "accepts jobs built in a loop and queued together" do
    expect_no_offenses(<<~RUBY)
      ActiveJob.perform_all_later(symbols.map { |symbol| SyncJob.new(symbol) })
    RUBY
  end
end
