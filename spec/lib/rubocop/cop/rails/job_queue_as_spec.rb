# frozen_string_literal: true

require "rubocop"
require "rubocop/rspec/cop_helper"
require "rubocop/rspec/expect_offense"
require "rubocop/rspec/shared_contexts"
require_relative "../../../../../lib/rubocop/cop/rails/job_queue_as"

RSpec.describe RuboCop::Cop::Rails::JobQueueAs do
  include CopHelper
  include RuboCop::RSpec::ExpectOffense

  include_context "config"

  it "accepts a job that names its lane" do
    expect_no_offenses(<<~RUBY)
      class SyncJob < ApplicationJob
        queue_as :imports

        def perform; end
      end
    RUBY
  end

  it "flags a job without a lane" do
    expect_offense(<<~RUBY)
      class SyncJob < ApplicationJob
            ^^^^^^^ Route `SyncJob` to a lane with `queue_as` (config/queue.yml, docs/adr/0001-market-data-freshness.md).
        def perform; end
      end
    RUBY
  end

  it "flags a namespaced job without a lane" do
    expect_offense(<<~RUBY)
      module Arena
        class DailyJob < ApplicationJob
              ^^^^^^^^ Route `DailyJob` to a lane with `queue_as` (config/queue.yml, docs/adr/0001-market-data-freshness.md).
        end
      end
    RUBY
  end

  it "ignores a class with no superclass" do
    expect_no_offenses(<<~RUBY)
      class Helper
      end
    RUBY
  end
end
